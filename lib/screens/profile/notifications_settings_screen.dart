import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_settings.dart';
import '../../app/widgets/brand/arah_ui.dart';

class NotificationsSettingsScreen extends StatefulWidget {
  const NotificationsSettingsScreen({super.key});

  @override
  State<NotificationsSettingsScreen> createState() =>
      _NotificationsSettingsScreenState();
}

class _NotificationsSettingsScreenState
    extends State<NotificationsSettingsScreen> {
  bool _newMessages = true;
  bool _taskUpdates = true;
  bool _bidNotifications = true;
  bool _marketing = false;
  bool _orderStatus = true;
  bool _soundEnabled = true;

  static const _kNewMessages = 'notif_new_messages';
  static const _kTaskUpdates = 'notif_task_updates';
  static const _kBidNotif = 'notif_bids';
  static const _kMarketing = 'notif_marketing';
  static const _kOrderStatus = 'notif_order_status';
  static const _kSound = 'notif_sound';

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _newMessages = prefs.getBool(_kNewMessages) ?? true;
      _taskUpdates = prefs.getBool(_kTaskUpdates) ?? true;
      _bidNotifications = prefs.getBool(_kBidNotif) ?? true;
      _marketing = prefs.getBool(_kMarketing) ?? false;
      _orderStatus = prefs.getBool(_kOrderStatus) ?? true;
      _soundEnabled = prefs.getBool(_kSound) ?? true;
    });
  }

  Future<void> _savePref(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  @override
  Widget build(BuildContext context) {
    return ArahScaffold(
      body: Column(
        children: [
          const ArahSettingsHeader(title: 'Notifications'),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    MT.pageHPadding,
                    MT.s8,
                    MT.pageHPadding,
                    MT.s32,
                  ),
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(left: 4, top: MT.s4),
                      child: Text(
                        'Choose which alerts you receive.',
                        style: MT.body,
                      ),
                    ),
                    ArahSettingsSection(
                      title: 'Activity',
                      children: [
                        _toggle(
                          'New Messages',
                          'Get notified when someone messages you',
                          Icons.chat_bubble_outline,
                          _newMessages,
                          (val) {
                            setState(() => _newMessages = val);
                            _savePref(_kNewMessages, val);
                          },
                        ),
                        _toggle(
                          'Task Updates',
                          'Status changes on your posted tasks',
                          Icons.assignment_outlined,
                          _taskUpdates,
                          (val) {
                            setState(() => _taskUpdates = val);
                            _savePref(_kTaskUpdates, val);
                          },
                        ),
                        _toggle(
                          'Bid Notifications',
                          'When someone bids on your task',
                          Icons.gavel_outlined,
                          _bidNotifications,
                          (val) {
                            setState(() => _bidNotifications = val);
                            _savePref(_kBidNotif, val);
                          },
                        ),
                        _toggle(
                          'Order Status',
                          'Updates on your active orders',
                          Icons.local_shipping_outlined,
                          _orderStatus,
                          (val) {
                            setState(() => _orderStatus = val);
                            _savePref(_kOrderStatus, val);
                          },
                        ),
                      ],
                    ),
                    ArahSettingsSection(
                      title: 'Sound & Display',
                      children: [
                        _toggle(
                          'Sound',
                          'Play sound for notifications',
                          Icons.volume_up_outlined,
                          _soundEnabled,
                          (val) {
                            setState(() => _soundEnabled = val);
                            _savePref(_kSound, val);
                          },
                        ),
                      ],
                    ),
                    ArahSettingsSection(
                      title: 'Marketing',
                      children: [
                        _toggle(
                          'Tips & Promotions',
                          'Deals, announcements and platform updates',
                          Icons.local_offer_outlined,
                          _marketing,
                          (val) {
                            setState(() => _marketing = val);
                            _savePref(_kMarketing, val);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// A row whose whole surface toggles its switch.
  Widget _toggle(
    String title,
    String subtitle,
    IconData icon,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return ArahSettingsRow(
      icon: icon,
      title: title,
      subtitle: subtitle,
      trailing: ArahSwitch(value: value, onChanged: onChanged),
      onTap: () => onChanged(!value),
    );
  }
}
