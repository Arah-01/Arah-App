import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import '../../provider/user_provider.dart';
import '../../screens/home/home_screen.dart';
import '../../screens/home/seller_home_screen.dart';
import '../../screens/orders/my_orders_screen.dart';
import '../../screens/chat/chat_list_screen.dart';
import '../../screens/profile/user_profile_screen.dart';
import '../theme/midnight_teal.dart';
import 'brand/arah_motion.dart';

class ArahBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final bool isSeller;

  /// Opt-in Midnight Teal styling. Routing is identical; only the look
  /// changes. Screens that have not been redesigned yet keep the default.
  final bool midnight;

  const ArahBottomNavBar({
    super.key,
    required this.currentIndex,
    this.isSeller = false,
    this.midnight = false,
  });

  void _navigate(int index, BuildContext context) {
    if (index == currentIndex) return;

    // A caller may ask for seller navigation for a user who is not (or is no
    // longer) eligible, e.g. while they finish an existing order.
    final sellerNav =
        isSeller && context.read<UserProvider>().canUseSellerScreens;

    Widget screen;
    switch (index) {
      case 0:
        // Home — return to the root (pop all until first) or replace
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) =>
                sellerNav ? const SellerHomeScreen() : const BuyerHomeScreen(),
          ),
          (route) => false,
        );
        return;
      case 1:
        screen = MyOrdersScreen(isSeller: sellerNav);
        break;
      case 2:
        screen = ChatListScreen(isSeller: sellerNav);
        break;
      case 3:
        screen = UserProfileScreen(isSeller: sellerNav);
        break;
      default:
        return;
    }

    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    if (midnight) {
      return _MidnightNav(
        currentIndex: currentIndex,
        onTap: (index) => _navigate(index, context),
      );
    }
    // Colors, elevation and label styles all come from
    // `bottomNavigationBarTheme` in AppTheme — nothing is hardcoded here.
    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: (index) => _navigate(index, context),
      items: const [
        BottomNavigationBarItem(
          icon: Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Icon(CupertinoIcons.house, size: 26),
          ),
          activeIcon: Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Icon(CupertinoIcons.house_fill, size: 26),
          ),
          label: "Home",
        ),
        BottomNavigationBarItem(
          icon: Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Icon(Icons.assignment_outlined, size: 26),
          ),
          activeIcon: Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Icon(Icons.assignment, size: 26),
          ),
          label: "Orders",
        ),
        BottomNavigationBarItem(
          icon: Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Icon(CupertinoIcons.chat_bubble, size: 26),
          ),
          activeIcon: Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Icon(CupertinoIcons.chat_bubble_fill, size: 26),
          ),
          label: "Chat",
        ),
        BottomNavigationBarItem(
          icon: Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Icon(CupertinoIcons.person, size: 26),
          ),
          activeIcon: Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Icon(CupertinoIcons.person_solid, size: 26),
          ),
          label: "Profile",
        ),
      ],
    );
  }
}


class _NavDest {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  const _NavDest(this.label, this.icon, this.activeIcon);
}

const _destinations = [
  _NavDest('Home', CupertinoIcons.house, CupertinoIcons.house_fill),
  _NavDest('Orders', Icons.assignment_outlined, Icons.assignment),
  _NavDest('Chat', CupertinoIcons.chat_bubble, CupertinoIcons.chat_bubble_fill),
  _NavDest('Profile', CupertinoIcons.person, CupertinoIcons.person_solid),
];

/// Midnight Teal bottom bar: same four destinations, the active one sits in
/// an elevated pill with a champagne icon.
class _MidnightNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  const _MidnightNav({required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // Material (not Container) owns the colour so the ripples stay visible.
    return Material(
      color: MT.bg,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: MT.border)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
            child: Row(
              children: [
                for (var i = 0; i < _destinations.length; i++)
                  Expanded(
                    child: _MidnightNavItem(
                      dest: _destinations[i],
                      selected: i == currentIndex,
                      onTap: () => onTap(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MidnightNavItem extends StatelessWidget {
  final _NavDest dest;
  final bool selected;
  final VoidCallback onTap;
  const _MidnightNavItem({
    required this.dest,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: dest.label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: arahDuration(context, 180),
                curve: Curves.easeOut,
                width: 60,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? MT.elevated : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  selected ? dest.activeIcon : dest.icon,
                  size: 22,
                  color: selected ? MT.champagne : MT.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dest.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: MT.font,
                  fontSize: 11.5,
                  height: 1.2,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? MT.text : MT.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
