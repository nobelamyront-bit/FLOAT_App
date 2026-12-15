import 'package:material_ui/material_ui.dart';
import '../state/float_controller.dart';
import '../theme/float_theme.dart';

Future<void> showDevPanelSheet(BuildContext context, FloatController controller) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF0F172A),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      final profiles = controller.sandbox.profiles;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.terminal, size: 16, color: FloatColors.gold),
                      SizedBox(width: 8),
                      Text(
                        'FLOAT SANDBOX / DEV',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.8,
                          color: FloatColors.gold,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Day ${controller.simState.dayNumber} • ${controller.simState.isReckoningTime ? '8PM Reckoning' : 'Morning Pop'}',
                    style: const TextStyle(fontSize: 11, color: FloatColors.mutedText),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: controller.currentUser?.id ?? '',
                dropdownColor: const Color(0xFF0F172A),
                decoration: const InputDecoration(labelText: 'Active User Switcher'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('— Signed Out (Login Screen) —')),
                  ...profiles.map(
                    (p) => DropdownMenuItem(
                      value: p.id,
                      child: Text(
                        '${p.displayName} (${p.age}, ${p.city.split(',').first}) • 💥 ${p.poppedCount}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (val) async {
                  Navigator.of(ctx).pop();
                  if (val != null && val.isNotEmpty) {
                    await controller.selectSandboxUser(val);
                  }
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: FloatColors.crimsonPop,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await controller.triggerReckoning(earlyBird: false);
                      },
                      icon: const Icon(Icons.access_time, size: 16),
                      label: const Text('Advance 8PM', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await controller.advanceNewDay();
                      },
                      icon: const Icon(Icons.refresh, size: 16),
                      label: Text('Day ${controller.simState.dayNumber + 1}'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await controller.resetSandboxDb();
                },
                child: const Text(
                  'Reset Sandbox DB to 20 Seeded Profiles',
                  style: TextStyle(color: FloatColors.coralSoft, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
