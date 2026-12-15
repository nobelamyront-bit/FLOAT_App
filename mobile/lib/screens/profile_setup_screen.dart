import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import '../data/seed_profiles.dart';
import '../models/float_models.dart';
import '../state/float_controller.dart';
import '../theme/float_theme.dart';

class ProfileSetupScreen extends StatefulWidget {
  final Profile initialUser;
  final FloatController controller;
  final VoidCallback? onCancel;

  const ProfileSetupScreen({
    super.key,
    required this.initialUser,
    required this.controller,
    this.onCancel,
  });

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _bioCtrl;
  late String _gender;
  late String _sexuality;
  late String _avatarUrl;
  late List<String> _photoUrls;
  late String _verificationStatus;
  String _verificationPhotoUrl = '';
  late List<String> _selectedTags;
  bool _uploading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final u = widget.initialUser;
    _nameCtrl = TextEditingController(text: u.displayName);
    _ageCtrl = TextEditingController(text: u.age.toString());
    _cityCtrl = TextEditingController(text: u.city);
    _bioCtrl = TextEditingController(text: u.bio);
    _gender = u.gender;
    _sexuality = u.sexuality;
    _avatarUrl = u.avatarUrl.isNotEmpty
        ? u.avatarUrl
        : 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=600&q=80';
    _selectedTags = List<String>.from(u.tags);
    _photoUrls = u.photoUrls.isNotEmpty
        ? List<String>.from(u.photoUrls).take(5).toList()
        : (u.avatarUrl.isNotEmpty ? [u.avatarUrl] : []);
    _verificationStatus = u.verificationStatus;
    _verificationPhotoUrl = u.verificationPhotoUrl ?? '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _cityCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  bool get _hasBannedPhrase =>
      RegExp(r'just ask|ig:|instagram|snapchat|@|whatsapp', caseSensitive: false)
          .hasMatch(_bioCtrl.text.trim());

  int get _bioLength => _bioCtrl.text.trim().length;
  bool get _isBioValid => _bioLength >= 150 && !_hasBannedPhrase;

  bool get _isFormValid {
    final age = int.tryParse(_ageCtrl.text.trim()) ?? 0;
    return _nameCtrl.text.trim().length >= 2 &&
        age >= 18 &&
        age <= 99 &&
        _isBioValid &&
        _selectedTags.length == 3;
  }

  Future<void> _pickAndUploadPhoto() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file == null) return;

    if (widget.controller.backendMode != BackendMode.cloud) {
      setState(() {
        _photoUrls = [..._photoUrls, file.path].take(5).toList();
        _avatarUrl = _photoUrls.first;
      });
      widget.controller.showToast('Photo added.');
      return;
    }

    setState(() => _uploading = true);
    try {
      final bytes = await file.readAsBytes();
      final ext = file.name.split('.').last.toLowerCase();
      final url = await widget.controller.cloud.uploadAvatarBytes(
        widget.initialUser.id,
        bytes,
        ext.isEmpty ? 'jpg' : ext,
      );
      setState(() {
        _photoUrls = [..._photoUrls, url].take(5).toList();
        _avatarUrl = _photoUrls.first;
      });
      widget.controller.showToast('Photo uploaded to Supabase Storage!');
    } catch (e) {
      widget.controller.showToast(e.toString());
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _submit() async {
    if (!_isFormValid || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.controller.saveProfile(
        widget.initialUser.copyWith(
          displayName: _nameCtrl.text.trim(),
          age: int.parse(_ageCtrl.text.trim()),
          gender: _gender,
          sexuality: _sexuality,
          city: _cityCtrl.text.trim(),
          avatarUrl: _avatarUrl,
          photoUrls: _photoUrls,
          verificationStatus: _verificationStatus,
          verificationPhotoUrl: _verificationPhotoUrl,
          bio: _bioCtrl.text.trim(),
          icebreaker1: _selectedTags[0],
          icebreaker2: _selectedTags[1],
          icebreaker3: _selectedTags[2],
        ),
      );
    } catch (e) {
      widget.controller.showToast(e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: FloatTheme.appBackgroundDecoration,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 36),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            CircleAvatar(radius: 5, backgroundColor: FloatColors.gold),
                            SizedBox(width: 10),
                            Text(
                              'FLOAT',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                letterSpacing: 4,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        if (widget.onCancel != null)
                          TextButton(
                            onPressed: widget.onCancel,
                            child: const Text('Cancel',
                                style: TextStyle(color: FloatColors.mutedText)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: FloatTheme.cardDecoration(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Strict Profile Gate',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'FLOAT requires a 150-character bio and 3 mandatory icebreakers before entering the daily pool.',
                            style: TextStyle(fontSize: 13, color: FloatColors.mutedText),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Image.network(
                                  _avatarUrl,
                                  width: 64,
                                  height: 64,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    width: 64,
                                    height: 64,
                                    color: const Color(0xFF1E293B),
                                    child: const Icon(Icons.person),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              OutlinedButton.icon(
                                onPressed: _uploading ? null : _pickAndUploadPhoto,
                                icon: const Icon(Icons.upload, size: 16, color: FloatColors.gold),
                                label: Text(_uploading ? 'Uploading...' : 'Upload Photo'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Photos: ${_photoUrls.length}/5',
                            style: const TextStyle(fontSize: 11, color: FloatColors.mutedText),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _verificationStatus == 'verified'
                                ? null
                                : () async {
                                    final file = await ImagePicker().pickImage(
                                      source: ImageSource.camera,
                                      preferredCameraDevice: CameraDevice.front,
                                      imageQuality: 85,
                                    );
                                    if (file == null) return;
                                    setState(() => _uploading = true);
                                    try {
                                      var uploadedUrl = file.path;
                                      if (widget.controller.backendMode == BackendMode.cloud) {
                                        final bytes = await file.readAsBytes();
                                        uploadedUrl = await widget.controller.cloud.uploadAvatarBytes(
                                          widget.initialUser.id,
                                          bytes,
                                          'jpg',
                                        );
                                      }
                                      if (!mounted) return;
                                      setState(() {
                                        _verificationPhotoUrl = uploadedUrl;
                                        _verificationStatus = 'pending';
                                      });
                                      widget.controller.showToast('Verification selfie submitted for review.');
                                    } catch (e) {
                                      if (!mounted) return;
                                      setState(() => _verificationStatus = 'unverified');
                                      widget.controller.showToast(e.toString());
                                    } finally {
                                      if (mounted) setState(() => _uploading = false);
                                    }
                                  },
                            icon: const Icon(Icons.verified_user_outlined, size: 16),
                            label: Text(
                              _verificationStatus == 'verified'
                                  ? 'Photo verified'
                                  : _verificationStatus == 'pending'
                                      ? 'Verification pending'
                                      : 'Submit photo verification',
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _nameCtrl,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(labelText: 'Display Name'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 100,
                                child: TextField(
                                  controller: _ageCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(labelText: 'Age (18+)'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _gender,
                                  dropdownColor: const Color(0xFF0F172A),
                                  decoration: const InputDecoration(labelText: 'Gender'),
                                  items: const ['Woman', 'Man', 'Non-binary']
                                      .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                                      .toList(),
                                  onChanged: (v) => setState(() => _gender = v ?? 'Woman'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _sexuality,
                                  dropdownColor: const Color(0xFF0F172A),
                                  decoration: const InputDecoration(labelText: 'Sexuality'),
                                  items: const ['Straight', 'Gay', 'Lesbian', 'Bisexual', 'Queer']
                                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                                      .toList(),
                                  onChanged: (v) => setState(() => _sexuality = v ?? 'Straight'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _cityCtrl,
                            decoration: const InputDecoration(labelText: 'City'),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'BIO (150+ CHARS • NO HANDLES)',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: FloatColors.mutedText,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: _isBioValid
                                      ? FloatColors.emeraldFloat.withValues(alpha: 0.2)
                                      : FloatColors.crimsonPop.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$_bioLength / 150',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: _isBioValid
                                        ? FloatColors.emeraldSoft
                                        : FloatColors.coralSoft,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _bioCtrl,
                            maxLines: 4,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText:
                                  'Write something specific about your weekends, niche obsessions, or ideal first date...',
                            ),
                          ),
                          if (_hasBannedPhrase) ...[
                            const SizedBox(height: 6),
                            const Text(
                              '⚠️ Social handles and "just ask" are banned on FLOAT.',
                              style: TextStyle(fontSize: 12, color: FloatColors.coralSoft),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'SELECT EXACTLY 3 ICEBREAKERS',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: FloatColors.mutedText,
                                ),
                              ),
                              Text(
                                '${_selectedTags.length} / 3',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: _selectedTags.length == 3
                                      ? FloatColors.emeraldSoft
                                      : FloatColors.coralSoft,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: icebreakerOptions.map((tag) {
                              final active = _selectedTags.contains(tag);
                              return FilterChip(
                                label: Text(tag, style: const TextStyle(fontSize: 12)),
                                selected: active,
                                selectedColor: FloatColors.gold,
                                labelStyle: TextStyle(
                                  color: active ? const Color(0xFF07090F) : const Color(0xFFCBD5E1),
                                  fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                                ),
                                backgroundColor: Colors.white.withValues(alpha: 0.05),
                                checkmarkColor: const Color(0xFF07090F),
                                onSelected: (_) {
                                  setState(() {
                                    if (active) {
                                      _selectedTags.remove(tag);
                                    } else if (_selectedTags.length < 3) {
                                      _selectedTags.add(tag);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 22),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: FloatColors.crimsonPop,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: const Color(0xFF1E293B),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: _isFormValid && !_saving && !_uploading ? _submit : null,
                            child: Text(
                              _saving
                                  ? 'SAVING...'
                                  : (_isFormValid
                                      ? 'SAVE PROFILE & ENTER FLOAT'
                                      : 'COMPLETE BIO (150+ CHARS) & 3 TAGS'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
