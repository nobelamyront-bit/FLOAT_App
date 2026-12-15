import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/float_models.dart';
import '../services/sandbox_service.dart';
import '../services/supabase_service.dart';

const String _settingsStorageKey = 'float_app_settings_v1';

class FloatController extends ChangeNotifier {
  final CloudSupabaseService cloud = CloudSupabaseService();
  final SandboxService sandbox = SandboxService();
  BackendMode backendMode = BackendMode.cloud;

  bool showSplash = true;
  Profile? currentUser;
  Profile? pendingUser;
  bool isEditingProfile = false;
  bool isViewingSettings = false;
  AppTab activeTab = AppTab.discover;
  String? selectedMatchId;
  SimState simState = SimState(
    dayNumber: (DateTime.now().millisecondsSinceEpoch ~/ (24 * 3600 * 1000)).clamp(1, 999999),
  );
  AppSettings settings = const AppSettings();
  MonetizationSummary monetization = const MonetizationSummary();
  int pendingReckoningCount = 0;
  int matchCount = 0;
  String? toastMessage;
  Timer? _toastTimer;
  StreamSubscription<dynamic>? _authSub;
  SharedPreferences? _prefs;

  int refreshCounter = 0;

  Future<void> init({bool supabaseReady = false}) async {
    _prefs = await SharedPreferences.getInstance();
    await sandbox.init();
    final cachedSettings = _prefs?.getString(_settingsStorageKey);
    if (cachedSettings != null && cachedSettings.isNotEmpty) {
      try {
        settings = AppSettings.fromJson(
          Map<String, dynamic>.from(jsonDecode(cachedSettings) as Map),
        );
      } catch (_) {}
    }

    if (supabaseReady && cloud.currentSession?.user != null) {
      await syncCloudSession();
    }

    if (supabaseReady) {
      _authSub = cloud.authStateChanges.listen((state) {
        if (state.session?.user != null) {
          syncCloudSession();
        } else {
          currentUser = null;
          pendingUser = null;
          isEditingProfile = false;
          isViewingSettings = false;
          notifyListeners();
        }
      });
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _authSub?.cancel();
    super.dispose();
  }

  void dismissSplash() {
    showSplash = false;
    notifyListeners();
  }

  void replaySplash() {
    showSplash = true;
    notifyListeners();
  }

  void showToast(String msg) {
    toastMessage = msg;
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(seconds: 3), () {
      toastMessage = null;
      notifyListeners();
    });
    notifyListeners();
  }

  void setTab(AppTab tab) {
    isViewingSettings = false;
    activeTab = tab;
    notifyListeners();
  }

  void selectMatch(String matchId) {
    selectedMatchId = matchId;
    notifyListeners();
  }

  void openSettings() {
    isViewingSettings = true;
    notifyListeners();
  }

  void closeSettings() {
    isViewingSettings = false;
    notifyListeners();
  }

  void openEditProfile() {
    isViewingSettings = false;
    isEditingProfile = true;
    notifyListeners();
  }

  void cancelEditProfile() {
    pendingUser = null;
    isEditingProfile = false;
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings next) async {
    settings = next;
    await _prefs?.setString(_settingsStorageKey, jsonEncode(next.toJson()));
    if (currentUser != null) {
      try {
        await cloud.upsertUserSettings(currentUser!.id, next);
      } catch (_) {}
    }
    refreshCounter++;
    notifyListeners();
  }

  Future<void> syncCloudSession() async {
    final user = cloud.currentSession?.user;
    if (user == null) return;
    backendMode = BackendMode.cloud;
    final profile = await cloud.getProfileById(user.id);
    if (profile == null) {
      pendingUser = Profile(
        id: user.id,
        displayName: user.email?.split('@').first ?? 'New Member',
        age: 27,
        gender: 'Woman',
        sexuality: 'Straight',
        city: 'Brooklyn, NY',
        lat: 40.6782,
        lng: -73.9442,
        bio: '',
        icebreaker1: '',
        icebreaker2: '',
        icebreaker3: '',
        avatarUrl:
            'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=600&q=80',
      );
      isEditingProfile = true;
      currentUser = null;
      notifyListeners();
      return;
    }

    currentUser = profile;
    pendingUser = null;
    isEditingProfile = false;
    final dayNum = (DateTime.now().millisecondsSinceEpoch ~/ (24 * 3600 * 1000)).clamp(1, 999999);
    simState = simState.copyWith(dayNumber: dayNum);

    try {
      final remoteSettings = await cloud.getUserSettings(profile.id);
      if (remoteSettings != null) {
        settings = remoteSettings;
        await _prefs?.setString(_settingsStorageKey, jsonEncode(remoteSettings.toJson()));
      }
    } catch (_) {}

    await refreshStats();
  }

  Future<void> refreshStats() async {
    refreshCounter++;
    if (currentUser == null) {
      notifyListeners();
      return;
    }
    if (backendMode == BackendMode.sandbox) {
      monetization = sandbox.getUserMonetization(currentUser!.id);
      final reck = sandbox.getReckoningQueue(currentUser!.id);
      final matches = sandbox.getMatchesForUser(currentUser!.id);
      pendingReckoningCount = reck.where((r) => r.status == 'pending').length;
      matchCount = matches.length;
      notifyListeners();
      return;
    }

    try {
      final results = await Future.wait([
        cloud.getUserMonetization(currentUser!.id),
        cloud.getReckoningQueue(currentUser!.id),
        cloud.getMatchesForUser(currentUser!.id),
        cloud.getProfileById(currentUser!.id),
      ]);
      monetization = results[0] as MonetizationSummary;
      final reck = results[1] as List<ReckoningItem>;
      final matches = results[2] as List<MatchRecord>;
      final refreshed = results[3] as Profile?;
      pendingReckoningCount = reck.where((r) => r.status == 'pending').length;
      matchCount = matches.length;
      if (refreshed != null) currentUser = refreshed;
    } catch (_) {}
    notifyListeners();
  }

  Future<void> saveProfile(Profile profile) async {
    final saved = backendMode == BackendMode.sandbox
        ? await sandbox.upsertProfile(profile)
        : await cloud.upsertProfile(profile);
    currentUser = saved;
    pendingUser = null;
    isEditingProfile = false;
    activeTab = AppTab.discover;
    await refreshStats();
    showToast('Profile saved for ${saved.displayName}');
  }

  Future<void> selectSandboxUser(String userId) async {
    backendMode = BackendMode.sandbox;
    final profile = await sandbox.signInAs(userId);
    if (profile != null) {
      currentUser = profile;
      pendingUser = null;
      isEditingProfile = false;
      isViewingSettings = false;
      activeTab = AppTab.discover;
      showToast('Signed in as ${profile.displayName} (Sandbox)');
    }
    await refreshStats();
  }

  Future<void> startNewSandboxProfile(String name) async {
    backendMode = BackendMode.sandbox;
    pendingUser = sandbox.createNewDraftProfile(name);
    currentUser = null;
    isEditingProfile = true;
    notifyListeners();
  }

  Future<void> resetSandboxDb() async {
    await sandbox.resetToSeed();
    refreshCounter++;
    showToast('Sandbox reset to seeded profiles');
  }

  Future<void> signOut() async {
    await cloud.signOut();
    await sandbox.signOut();
    backendMode = BackendMode.cloud;
    currentUser = null;
    pendingUser = null;
    isEditingProfile = false;
    isViewingSettings = false;
    selectedMatchId = null;
    showToast('Signed out');
    notifyListeners();
  }

  Future<void> triggerReckoning({required bool earlyBird}) async {
    if (backendMode == BackendMode.sandbox) {
      await sandbox.advanceToReckoning(
        currentUser?.id,
        earlyBird: earlyBird,
      );
      simState = simState.copyWith(isReckoningTime: true, isEarlyBirdHour: earlyBird);
      activeTab = AppTab.matches;
      monetization = sandbox.getUserMonetization(currentUser?.id ?? '');
      pendingReckoningCount =
          sandbox.getReckoningQueue(currentUser?.id ?? '').where((r) => r.status == 'pending').length;
      refreshCounter++;
      notifyListeners();
      showToast('Sandbox reckoning simulated!');
      return;
    }
    try {
      await cloud.runReckoning(simState.dayNumber);
      simState = simState.copyWith(isReckoningTime: true, isEarlyBirdHour: earlyBird);
      activeTab = AppTab.matches;
      await refreshStats();
      showToast('Reckoning synced!');
    } catch (e) {
      showToast(e.toString());
    }
  }

  Future<void> advanceNewDay() async {
    if (backendMode == BackendMode.sandbox) {
      await sandbox.advanceNewDay();
      simState = sandbox.simState;
      activeTab = AppTab.discover;
      refreshCounter++;
      notifyListeners();
      return;
    }
    simState = simState.copyWith(
      dayNumber: simState.dayNumber + 1,
      isReckoningTime: false,
      isEarlyBirdHour: false,
    );
    activeTab = AppTab.discover;
    refreshCounter++;
    notifyListeners();
  }

  Future<void> launchPaystackCheckout({
    required String productKey,
    String? matchId,
    String? icebreakerText,
  }) async {
    final url = await cloud.createPaystackCheckout(
      productKey: productKey,
      matchId: matchId,
      icebreakerText: icebreakerText,
    );
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw Exception('Could not open Paystack checkout browser');
    }
  }
}
