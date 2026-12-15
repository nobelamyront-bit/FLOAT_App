import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import '../models/float_models.dart';
import '../theme/float_theme.dart';

class FloatingNavBar extends StatelessWidget {
  final AppTab activeTab;
  final int matchCount;
  final int pendingReckoningCount;
  final ValueChanged<AppTab> onSelectTab;

  const FloatingNavBar({
    super.key,
    required this.activeTab,
    required this.matchCount,
    required this.pendingReckoningCount,
    required this.onSelectTab,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xE60C101A),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: FloatColors.champagne.withValues(alpha: 0.16)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.78),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      _NavItem(
                        icon: Icons.home_rounded,
                        label: 'Discover',
                        selected: activeTab == AppTab.discover,
                        onTap: () => onSelectTab(AppTab.discover),
                      ),
                      _NavItem(
                        icon: Icons.chat_bubble_outline_rounded,
                        label: 'Chats',
                        selected: activeTab == AppTab.chats,
                        dotAlert: matchCount > 0,
                        onTap: () => onSelectTab(AppTab.chats),
                      ),
                      _NavItem(
                        icon: Icons.favorite_border_rounded,
                        label: 'Matches',
                        selected: activeTab == AppTab.matches,
                        badgeCount: pendingReckoningCount,
                        onTap: () => onSelectTab(AppTab.matches),
                      ),
                      _NavItem(
                        icon: Icons.explore_outlined,
                        label: 'Explore',
                        selected: activeTab == AppTab.explore,
                        onTap: () => onSelectTab(AppTab.explore),
                      ),
                      _NavItem(
                        icon: Icons.person_outline_rounded,
                        label: 'Profile',
                        selected: activeTab == AppTab.profile,
                        onTap: () => onSelectTab(AppTab.profile),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool dotAlert;
  final int badgeCount;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dotAlert = false,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? FloatColors.gold : FloatColors.mutedText;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: BoxDecoration(
            color: selected ? FloatColors.gold.withValues(alpha: 0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, size: 20, color: color),
                  if (dotAlert)
                    Positioned(
                      top: -2,
                      right: -4,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: FloatColors.crimsonPop,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  if (badgeCount > 0)
                    Positioned(
                      top: -5,
                      right: -9,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: FloatColors.crimsonPop,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$badgeCount',
                          style: const TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
