import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:float_mobile/main.dart';
import 'package:float_mobile/models/float_models.dart';
import 'package:float_mobile/services/sandbox_service.dart';
import 'package:float_mobile/state/float_controller.dart';
import 'package:float_mobile/utils/compatibility.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('SandboxService enforces orientation priority, Pop Shield, and Super Float', () async {
    final sandbox = SandboxService();
    await sandbox.init();

    final maya = sandbox.getProfileById('usr_01')!;
    final julian = sandbox.getProfileById('usr_02')!;
    final initialJulianPops = julian.poppedCount;

    // Julian activates Pop Shield (2 Bubbles)
    final shieldErr = await sandbox.spendBubblesForPerk(julian.id, BubblePerkType.popShield, 1);
    expect(shieldErr, isNull);
    expect(sandbox.getUserMonetization(julian.id).isPopShieldActive, isTrue);

    // Maya gets 10 daily picks prioritizing mutually compatible orientations
    final picks = await sandbox.getDailyPicks(maya.id, 1);
    expect(picks.length, 10);
    expect(picks.any((p) => p.isWildcard), isTrue);
    final firstProfile = sandbox.getProfileById(picks.first.suggestedUserId)!;
    expect(isMutuallyCompatibleOrientation(maya, firstProfile), isTrue);

    // Maya pops Julian; Pop Shield prevents poppedCount increment
    final julianPick = picks.firstWhere((p) => p.suggestedUserId == julian.id);
    await sandbox.saveDecision(julianPick.id, 'pop');
    expect(sandbox.getProfileById(julian.id)!.poppedCount, initialJulianPops);

    // Super Float pins Maya to #1 of targeted users
    final sfErr = await sandbox.spendBubblesForPerk(maya.id, BubblePerkType.superFloat, 1);
    expect(sfErr, isNull);
    expect(sandbox.getUserMonetization(maya.id).superFloatedOnDay[1], isTrue);
  });

  testWidgets('FloatApp renders splash, transitions to LoginScreen, and enters Discover',
      (tester) async {
    final controller = FloatController();
    await controller.init(supabaseReady: false);

    await tester.pumpWidget(FloatApp(controller: controller));
    expect(find.text('TAP ANYWHERE TO ENTER'), findsOneWidget);

    await tester.tap(find.text('TAP ANYWHERE TO ENTER'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 2200));

    expect(find.text('Instant Sandbox Sign-In'), findsOneWidget);

    // Sign in as Maya Lin and allow DiscoverScreen async picks load to settle
    await tester.runAsync(() => controller.selectSandboxUser('usr_01'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('POP'), findsOneWidget);
    expect(find.text('FLOAT'), findsWidgets);
    expect(find.text('Discover'), findsOneWidget);
    expect(find.text('Explore'), findsOneWidget);
  });
}
