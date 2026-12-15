import 'package:material_ui/material_ui.dart';
import '../models/float_models.dart';
import '../state/float_controller.dart';
import '../theme/float_theme.dart';

class StoreScreen extends StatelessWidget {
  final FloatController controller;

  const StoreScreen({super.key, required this.controller});

  Future<void> _buyFloatPlus(String plan) async {
    final user = controller.currentUser!;
    if (controller.backendMode == BackendMode.sandbox) {
      await controller.sandbox
          .simulatePurchaseFloatPlus(user.id, quarterly: plan == 'quarterly');
      await controller.refreshStats();
      controller.showToast(
        'Simulated Purchase: FLOAT+ (${plan == 'quarterly' ? '\$24.99/qtr' : '\$9.99/mo'}) unlocked!',
      );
      return;
    }

    try {
      await controller.launchPaystackCheckout(
        productKey: plan == 'quarterly' ? 'float_plus_quarterly' : 'float_plus_monthly',
      );
    } catch (e) {
      controller.showToast(e.toString());
    }
  }

  Future<void> _buyBubbles(int count, String priceLabel) async {
    final user = controller.currentUser!;
    if (controller.backendMode == BackendMode.sandbox) {
      await controller.sandbox.simulatePurchaseBubbles(user.id, count);
      await controller.refreshStats();
      controller.showToast('Simulated Purchase: +$count Bubbles ($priceLabel) added!');
      return;
    }

    try {
      await controller.launchPaystackCheckout(
        productKey: count == 15 ? 'bubbles_15' : 'bubbles_5',
      );
    } catch (e) {
      controller.showToast(e.toString());
    }
  }

  Future<void> _usePerk(BubblePerkType perk, String label) async {
    final user = controller.currentUser!;
    final day = controller.simState.dayNumber;

    if (controller.backendMode == BackendMode.sandbox) {
      final err = await controller.sandbox.spendBubblesForPerk(user.id, perk, day);
      if (err != null) {
        controller.showToast(err);
      } else {
        await controller.refreshStats();
        controller.showToast('Activated $label!');
      }
      return;
    }

    try {
      await controller.cloud.spendBubblesForPerk(perk, day);
      await controller.refreshStats();
      controller.showToast('Activated $label!');
    } catch (e) {
      controller.showToast(e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final mon = controller.monetization;
    final day = controller.simState.dayNumber;
    final isCloud = controller.backendMode == BackendMode.cloud;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // FLOAT+ Tier 1
              Container(
                padding: const EdgeInsets.all(20),
                decoration: FloatTheme.cardDecoration(highlighted: true),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '👑 TIER 1 • FLOAT+ SUBSCRIPTION',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.8,
                            color: FloatColors.gold,
                          ),
                        ),
                        if (mon.isFloatPlus)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: FloatColors.emeraldFloat.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              '✓ ACTIVE',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: FloatColors.emeraldSoft,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Curiosity, ego & second chances — never extra picks.',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 14),
                    const _PerkInfoRow(
                        title: '⏰ Early Bird (6PM)',
                        desc: 'Unlock the 8:00 PM Reckoning 2 hours early at 6:00 PM.'),
                    const _PerkInfoRow(
                        title: '👻 Ghost Float',
                        desc: 'Hide your public Popped Count for 7 days (displays "?").'),
                    const _PerkInfoRow(
                        title: '↩️ 1 Daily Rewind',
                        desc: 'Undo an accidental pop and re-inflate that balloon.'),
                    const _PerkInfoRow(
                        title: '👁️ See Who Popped You',
                        desc: 'Reveal everyone who popped you on your Profile tab.'),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: FloatColors.crimsonPop,
                            foregroundColor: Colors.white,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () => _buyFloatPlus('monthly'),
                          child: Text(
                            isCloud
                                ? 'SUBSCRIBE • R179 / MONTH'
                                : 'SIMULATE • \$9.99 / MONTH',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: FloatColors.gold,
                            foregroundColor: const Color(0xFF07090F),
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () => _buyFloatPlus('quarterly'),
                          child: Text(
                            isCloud
                                ? 'GET 90 DAYS • R449 / QTR'
                                : 'SIMULATE • \$24.99 / QTR',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Bubbles Tier 2
              Container(
                padding: const EdgeInsets.all(20),
                decoration: FloatTheme.cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🫧 TIER 2 • BUBBLES CURRENCY (${mon.bubbles} AVAILABLE)',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.6,
                        color: FloatColors.gold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Spend Bubbles on Ego & Wildcard Boosts',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () => _buyBubbles(5, isCloud ? 'R55' : '\$2.99'),
                          child: Text(isCloud ? '+5 Bubbles (R55)' : '+5 Bubbles (\$2.99)'),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: FloatColors.gold,
                            foregroundColor: const Color(0xFF07090F),
                          ),
                          onPressed: () => _buyBubbles(15, isCloud ? 'R129' : '\$6.99'),
                          child: Text(
                            isCloud ? '+15 Bubbles (R129)' : '+15 Bubbles (\$6.99)',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _BubbleBoostCard(
                      title: 'Super Float',
                      cost: '1 Bubble',
                      desc: 'Pin your profile to the #1 spot of 5 compatible users’ daily picks today.',
                      done: mon.superFloatedOnDay[day] == true,
                      doneLabel: '✓ Pinned Today',
                      actionLabel: 'Use 1 Bubble',
                      onTap: () => _usePerk(
                          BubblePerkType.superFloat, 'Super Float (Pinned to 5 users)'),
                    ),
                    const SizedBox(height: 10),
                    _BubbleBoostCard(
                      title: 'Pop Shield (24h)',
                      cost: '2 Bubbles',
                      desc: 'Immune for 24 hours — nobody can increment your Popped Count.',
                      done: mon.isPopShieldActive,
                      doneLabel: '🛡️ Shield Active',
                      actionLabel: 'Use 2 Bubbles',
                      onTap: () => _usePerk(BubblePerkType.popShield, '24h Pop Shield'),
                    ),
                    const SizedBox(height: 10),
                    _BubbleBoostCard(
                      title: 'Wildcard Pass',
                      cost: '3 Bubbles',
                      desc: 'Inject 5 extra out-of-type Wildcard profiles into today’s stack.',
                      done: mon.wildcardPassOnDay[day] == true,
                      doneLabel: '✓ +5 Wildcards Added',
                      actionLabel: 'Use 3 Bubbles',
                      onTap: () => _usePerk(
                          BubblePerkType.wildcardPass, 'Wildcard Pass (+5 Picks)'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PerkInfoRow extends StatelessWidget {
  final String title;
  final String desc;

  const _PerkInfoRow({required this.title, required this.desc});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w800, color: FloatColors.gold)),
          const SizedBox(height: 3),
          Text(desc, style: const TextStyle(fontSize: 12, color: FloatColors.mutedText)),
        ],
      ),
    );
  }
}

class _BubbleBoostCard extends StatelessWidget {
  final String title;
  final String cost;
  final String desc;
  final bool done;
  final String doneLabel;
  final String actionLabel;
  final VoidCallback onTap;

  const _BubbleBoostCard({
    required this.title,
    required this.cost,
    required this.desc,
    required this.done,
    required this.doneLabel,
    required this.actionLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$title • $cost',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                const SizedBox(height: 4),
                Text(desc, style: const TextStyle(fontSize: 12, color: FloatColors.mutedText)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: done
                  ? FloatColors.emeraldFloat.withValues(alpha: 0.25)
                  : Colors.white.withValues(alpha: 0.12),
              foregroundColor: done ? FloatColors.emeraldSoft : Colors.white,
            ),
            onPressed: done ? null : onTap,
            child: Text(done ? doneLabel : actionLabel,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
