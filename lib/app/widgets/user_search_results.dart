import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../provider/user_search_controller.dart';
import '../theme/app_theme.dart';
import '../theme/midnight_teal.dart';

/// Results panel for [UserSearchController]: searching / error / empty /
/// list. Renders nothing until the query is long enough to search.
class UserSearchResults extends StatelessWidget {
  final UserSearchController controller;
  final void Function(UserModel user)? onUserTap;

  const UserSearchResults({
    super.key,
    required this.controller,
    this.onUserTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        if (!controller.isActive) return const SizedBox.shrink();
        final colors = AppTheme.colorsOf(context);

        Widget body;
        if (controller.error != null) {
          body = _message(context, Icons.error_outline, controller.error!,
              colors.error);
        } else if (controller.isSearching && controller.users.isEmpty) {
          body = const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: MT.champagne),
              ),
            ),
          );
        } else if (controller.hasNoResults) {
          body = _message(context, Icons.person_search_outlined,
              'No users found for "${controller.query}"', colors.secondaryText);
        } else {
          body = ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: controller.users.length,
            itemBuilder: (context, index) {
              final user = controller.users[index];
              final photo = user.photoUrl;
              final hasPhoto = photo != null && photo.isNotEmpty;
              return ListTile(
                leading: CircleAvatar(
                  backgroundImage: hasPhoto ? NetworkImage(photo) : null,
                  child: hasPhoto
                      ? null
                      : Text(user.name.isNotEmpty
                          ? user.name[0].toUpperCase()
                          : '?'),
                ),
                title: Text(user.name),
                subtitle: Text(user.role),
                trailing: onUserTap != null
                    ? const Icon(Icons.chevron_right, size: 20)
                    : null,
                onTap: onUserTap == null ? null : () => onUserTap!(user),
              );
            },
          );
        }

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: body,
        );
      },
    );
  }

  Widget _message(
      BuildContext context, IconData icon, String text, Color color) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 13, color: color)),
          ),
        ],
      ),
    );
  }
}
