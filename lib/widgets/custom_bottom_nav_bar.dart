import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/theme/app_colors.dart';
import '../providers/app_providers.dart';

class NavTabItem {
  final String label;
  final String iconAsset;

  const NavTabItem({
    required this.label,
    required this.iconAsset,
  });
}

class CustomBottomNavBar extends ConsumerWidget {
  const CustomBottomNavBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final activeIndex = ref.watch(bottomNavIndexProvider);

    final List<NavTabItem> tabs = [
      const NavTabItem(
        label: 'Log',
        iconAsset: 'assets/icons/ic_log.svg',
      ),
      const NavTabItem(
        label: 'Inventory',
        iconAsset: 'assets/icons/ic_inventory.svg',
      ),
      if (user.canAccessBusinessRecords)
        const NavTabItem(
          label: 'Records',
          iconAsset: 'assets/icons/ic_records.svg',
        ),
      if (user.canAccessBIRBooks)
        const NavTabItem(
          label: 'Books',
          iconAsset: 'assets/icons/ic_books.svg',
        ),
      const NavTabItem(
        label: 'Profile',
        iconAsset: 'assets/icons/ic_profile.svg',
      ),
    ];

    final safeIndex = activeIndex >= tabs.length ? 0 : activeIndex;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: AppColors.line, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: List.generate(tabs.length, (index) {
              final tab = tabs[index];
              final isSelected = index == safeIndex;
              final color = isSelected ? AppColors.green : AppColors.muted;

              return Expanded(
                child: InkWell(
                  onTap: () {
                    ref.read(bottomNavIndexProvider.notifier).state = index;
                  },
                  child: Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      if (isSelected)
                        Container(
                          width: 34,
                          height: 3,
                          decoration: const BoxDecoration(
                            color: AppColors.green,
                            borderRadius: BorderRadius.vertical(
                              bottom: Radius.circular(2),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SvgPicture.asset(
                              tab.iconAsset,
                              width: 21,
                              height: 21,
                              colorFilter: ColorFilter.mode(
                                color,
                                BlendMode.srcIn,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              tab.label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: color,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
