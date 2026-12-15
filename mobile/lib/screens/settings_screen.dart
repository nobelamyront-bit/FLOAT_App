import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/float_models.dart';
import '../state/float_controller.dart';
import '../theme/float_theme.dart';

class SettingsScreen extends StatefulWidget {
  final FloatController controller;

  const SettingsScreen({super.key, required this.controller});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late AppSettings _draft;

  @override
  void initState() {
    super.initState();
    _draft = widget.controller.settings;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('App Settings'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: FloatTheme.cardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Age range: ${_draft.minAge}–${_draft.maxAge}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _draft.minAge,
                          items: [for (var age = 18; age <= 99; age++) DropdownMenuItem(value: age, child: Text('$age'))],
                          onChanged: (value) {
                            if (value != null) setState(() => _draft = _draft.copyWith(minAge: value));
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _draft.maxAge,
                          items: [for (var age = 18; age <= 99; age++) DropdownMenuItem(value: age, child: Text('$age'))],
                          onChanged: (value) {
                            if (value != null) setState(() => _draft = _draft.copyWith(maxAge: value));
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text('Maximum distance: ${_draft.maxDistanceKm} km'),
                  Slider(
                    value: _draft.maxDistanceKm.toDouble(),
                    min: 5,
                    max: 500,
                    divisions: 99,
                    onChanged: (value) => setState(
                      () => _draft = _draft.copyWith(maxDistanceKm: value.round()),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Strict orientation matching'),
                    value: _draft.strictOrientation,
                    onChanged: (value) => setState(() => _draft = _draft.copyWith(strictOrientation: value)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Sounds'),
                    value: _draft.soundEnabled,
                    onChanged: (value) => setState(() => _draft = _draft.copyWith(soundEnabled: value)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Haptics'),
                    value: _draft.hapticsEnabled,
                    onChanged: (value) => setState(() => _draft = _draft.copyWith(hapticsEnabled: value)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Reckoning reminders'),
                    value: _draft.reckoningReminders,
                    onChanged: (value) => setState(() => _draft = _draft.copyWith(reckoningReminders: value)),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final status = await Permission.notification.request();
                      if (status.isGranted) {
                        setState(() => _draft = _draft.copyWith(reckoningReminders: true));
                        widget.controller.showToast('Notification permission enabled.');
                      } else {
                        setState(() => _draft = _draft.copyWith(reckoningReminders: false));
                        widget.controller.showToast('Notification permission was not granted.');
                      }
                    },
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text('Enable notifications'),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: () async {
                      if (_draft.minAge > _draft.maxAge) {
                        widget.controller.showToast('Minimum age cannot exceed maximum age.');
                        return;
                      }
                      await widget.controller.updateSettings(_draft);
                      widget.controller.closeSettings();
                      widget.controller.showToast('App settings saved.');
                    },
                    child: const Text('SAVE SETTINGS'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
