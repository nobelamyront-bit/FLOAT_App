import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/float_config.dart';
import 'models/float_models.dart';
import 'screens/discover_screen.dart';
import 'screens/login_screen.dart';
import 'screens/matches_chat_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'screens/reckoning_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/store_screen.dart';
import 'screens/settings_screen.dart';
import 'state/float_controller.dart';
import 'theme/float_theme.dart';
import 'widgets/dev_panel_sheet.dart';
import 'widgets/float_brand_logo.dart';
import 'widgets/floating_nav_bar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var supabaseReady = false;
  if (FloatConfig.isSupabaseConfigured) {
    try {
      await Supabase.initialize(
        url: FloatConfig.supabaseUrl,
        publishableKey: FloatConfig.supabasePublishableKey,
      );
      supabaseReady = true;
    } catch (_) {
      supabaseReady = false;
    }
  }

  final controller = FloatController();
  await controller.init(supabaseReady: supabaseReady);
  runApp(FloatApp(controller: controller));
}

class FloatApp extends StatelessWidget {
  final FloatController controller;

  const FloatApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FLOAT — Meet • Connect • Belong',
      debugShowCheckedModeBanner: false,
      theme: FloatTheme.buildTheme(),
      home: FloatShell(controller: controller),
    );
  }
}

class FloatShell extends StatelessWidget {
  final FloatController controller;

  const FloatShell({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        Widget screen;

        if (controller.isViewingSettings) {
          screen = SettingsScreen(controller: controller);
        } else if (controller.isEditingProfile &&
            (controller.pendingUser != null || controller.currentUser != null)) {
          final target = controller.pendingUser ?? controller.currentUser!;
          screen = ProfileSetupScreen(
            initialUser: target,
            controller: controller,
            onCancel: controller.currentUser != null ? controller.cancelEditProfile : null,
          );
        } else if (controller.currentUser == null) {
          screen = LoginScreen(controller: controller);
        } else {
          screen = Scaffold(
            extendBody: true,
            body: Container(
              decoration: FloatTheme.appBackgroundDecoration,
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    // Sticky Obsidian Top Brand Bar
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: FloatColors.obsidian.withValues(alpha: 0.8),
                        border: Border(
                          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () => controller.setTab(AppTab.discover),
                            onDoubleTap: controller.replaySplash,
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: FloatColors.deepSurface,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: FloatColors.champagne.withValues(alpha: 0.28)),
                                  ),
                                  child: const FloatBrandLogo(width: 26, height: 30),
                                ),
                                const SizedBox(width: 10),
                                const Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'FLOAT',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 3.6,
                                      ),
                                    ),
                                    Text(
                                      'MEET • CONNECT • BELONG',
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 2.2,
                                        color: FloatColors.mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Row(
                            children: [
                              if (FloatConfig.enableSandbox &&
                                  controller.backendMode == BackendMode.sandbox)
                                IconButton(
                                  tooltip: 'Sandbox Dev Panel',
                                  onPressed: () => showDevPanelSheet(context, controller),
                                  icon: const Icon(Icons.terminal,
                                      size: 19, color: FloatColors.crimsonPop),
                                ),
                              IconButton(
                                tooltip: 'App Settings',
                                onPressed: controller.openSettings,
                                icon: const Icon(Icons.settings_outlined,
                                    size: 19, color: Colors.white70),
                              ),
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  IconButton(
                                    tooltip: '8:00 PM Reckoning',
                                    onPressed: () => controller.triggerReckoning(
                                      earlyBird: controller.monetization.isFloatPlus,
                                    ),
                                    icon: const Icon(Icons.notifications_none_rounded,
                                        size: 20, color: Colors.white),
                                  ),
                                  if (controller.pendingReckoningCount > 0)
                                    const Positioned(
                                      top: 10,
                                      right: 10,
                                      child: CircleAvatar(
                                        radius: 4.5,
                                        backgroundColor: FloatColors.gold,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Active Tab Content
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: switch (controller.activeTab) {
                          AppTab.discover => DiscoverScreen(
                              key: const ValueKey('discover'),
                              controller: controller,
                            ),
                          AppTab.chats => MatchesChatScreen(
                              key: const ValueKey('chats'),
                              controller: controller,
                            ),
                          AppTab.matches => ReckoningScreen(
                              key: const ValueKey('matches'),
                              controller: controller,
                            ),
                          AppTab.explore => StoreScreen(
                              key: const ValueKey('explore'),
                              controller: controller,
                            ),
                          AppTab.profile => ProfileScreen(
                              key: const ValueKey('profile'),
                              controller: controller,
                            ),
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            bottomNavigationBar: FloatingNavBar(
              activeTab: controller.activeTab,
              matchCount: controller.matchCount,
              pendingReckoningCount: controller.pendingReckoningCount,
              onSelectTab: controller.setTab,
            ),
          );
        }

        return Stack(
          children: [
            screen,
            if (controller.showSplash)
              SplashScreen(onComplete: controller.dismissSplash),
            if (controller.toastMessage != null)
              Positioned(
                top: MediaQuery.of(context).padding.top + 12,
                left: 20,
                right: 20,
                child: IgnorePointer(
                  child: Center(
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                              color: FloatColors.gold.withValues(alpha: 0.35)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.6),
                              blurRadius: 18,
                            ),
                          ],
                        ),
                        child: Text(
                          controller.toastMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: FloatColors.ivoryText,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
