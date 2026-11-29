import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';

/// True when a notification points at a booking rather than an order.
bool isBookingNote(AppNotification n) => const ['booking', 'booking_message', 'recommendation'].contains(n.type);

/// Mockup 15 — Notifications. Works for every account type; [onOpen] decides where a tap goes.
class NotificationsScreen extends StatelessWidget {
  final void Function(BuildContext context, AppNotification n)? onOpen;
  final bool asTab;
  const NotificationsScreen({super.key, this.onOpen, this.asTab = false});

  static (IconData, Color) style(String type) => switch (type) {
        'order' => (Icons.local_shipping_outlined, AppColors.forest),
        'job' => (Icons.handyman_outlined, AppColors.cognac600),
        'delivered' => (Icons.check_circle_outline_rounded, AppColors.success),
        'cancel' => (Icons.cancel_outlined, AppColors.error),
        'booking' => (Icons.event_available_outlined, AppColors.info),
        'recommendation' => (Icons.design_services_outlined, const Color(0xFF6B3F6B)),
        'order_message' || 'booking_message' => (Icons.chat_bubble_outline_rounded, AppColors.forest500),
        'review' => (Icons.star_outline_rounded, AppColors.gold),
        'welcome' => (Icons.waving_hand_outlined, AppColors.cognac600),
        _ => (Icons.notifications_none_rounded, AppColors.forest),
      };

  void _defaultOpen(BuildContext context, AppNotification n) {
    if (n.ref.isEmpty) return;
    Navigator.push(context, fadeRoute(isBookingNote(n) ? BookingDetailScreen(bookingId: n.ref) : TrackOrderScreen(orderId: n.ref)));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    final items = s.notifications;
    final actions = [if (s.unread > 0) TextButton(onPressed: () => s.db.markAllRead(items), child: const Text('Mark all read'))];
    return Scaffold(
      appBar: asTab ? AppBar(title: const Text('Notifications'), actions: actions) : simpleBar(context, 'Notifications', actions: actions),
      body: items.isEmpty
          ? const EmptyState(icon: Icons.notifications_none_rounded, title: 'All quiet', text: 'Orders, bookings and messages will show up here.')
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), itemCount: items.length,
              itemBuilder: (_, i) {
                final n = items[i];
                final (icon, color) = style(n.type);
                return FadeSlideIn(index: i, child: Material(
                  color: n.read ? Colors.transparent : fade(AppColors.forest100, .6),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      if (!n.read) s.db.markAllRead([n]);
                      (onOpen ?? _defaultOpen)(context, n);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(width: 8, height: 8, margin: const EdgeInsets.only(top: 14), decoration: BoxDecoration(shape: BoxShape.circle, color: n.read ? Colors.transparent : color)),
                        const SizedBox(width: 8),
                        IconTile(icon, bg: fade(color, .12), fg: color, size: 36),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(n.title, style: ui(13.5, weight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(n.body, style: ui(12.5, color: AppColors.ink2)),
                          const SizedBox(height: 3),
                          Text(timeAgo(n.createdAt), style: ui(11, color: AppColors.muted)),
                        ])),
                        if (n.ref.isNotEmpty) const Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 20),
                      ]),
                    ),
                  ),
                ));
              },
            ),
    );
  }
}
