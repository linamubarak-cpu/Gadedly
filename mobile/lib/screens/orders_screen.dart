import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/firebase_services.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/order_widgets.dart';
import '../widgets/ui.dart';
import 'shell.dart';

/// Orders tab — the customer's order history.
class OrdersScreen extends StatefulWidget {
  final bool pushed;
  const OrdersScreen({super.key, this.pushed = false});
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _filter = 'All';
  Stream<List<AppOrder>>? _stream;

  @override
  Widget build(BuildContext context) {
    final s = context.read<SessionProvider>();
    _stream ??= s.db.ordersForCustomer(s.uid);
    return Scaffold(
      appBar: widget.pushed ? simpleBar(context, 'My Orders') : AppBar(title: const Text('My Orders')),
      body: StreamBuilder<List<AppOrder>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return EmptyState(icon: Icons.cloud_off_rounded, title: 'Couldn’t load orders', text: AuthService.message(snap.error!));
          if (!snap.hasData) return ListView(padding: const EdgeInsets.all(20), children: List.generate(4, (_) => const Padding(padding: EdgeInsets.only(bottom: 12), child: Shimmer(height: 88))));
          final all = snap.data!;
          final orders = switch (_filter) { 'Active' => all.where((o) => o.active).toList(), 'Delivered' => all.where((o) => o.delivered).toList(), 'Cancelled' => all.where((o) => o.cancelled).toList(), _ => all };
          return Column(children: [
            PillChips(options: const ['All', 'Active', 'Delivered', 'Cancelled'], selected: _filter, onSelected: (f) => setState(() => _filter = f)),
            const SizedBox(height: 12),
            Expanded(child: orders.isEmpty
                ? EmptyState(icon: Icons.receipt_long_outlined, title: all.isEmpty ? 'No orders yet' : 'Nothing here', text: all.isEmpty ? 'When you place an order it will appear here with live tracking.' : 'No orders match this filter.',
                    action: all.isEmpty ? 'Start shopping' : null, onAction: all.isEmpty ? () { if (widget.pushed) Navigator.pop(context); ShellController.of(context).go(1); } : null)
                : ListView.builder(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), itemCount: orders.length, itemBuilder: (_, i) => FadeSlideIn(index: i, child: OrderRow(orders[i], onTap: () => Navigator.push(context, fadeRoute(TrackOrderScreen(orderId: orders[i].id)))))),
            ),
          ]);
        },
      ),
    );
  }
}

/// Order list row shared by customer and business screens.
class OrderRow extends StatelessWidget {
  final AppOrder o;
  final VoidCallback onTap;
  final String? subtitle;
  const OrderRow(this.o, {super.key, required this.onTap, this.subtitle});
  @override
  Widget build(BuildContext context) {
    final pct = o.cancelled ? 0.0 : o.status / OrderStatus.last;
    return Panel(
      margin: const EdgeInsets.only(bottom: 10), onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(10), child: AppImage(o.items.isEmpty ? '' : o.items.first.image, width: 50, height: 50)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Order #${o.shortId}', style: ui(14, weight: FontWeight.w800)),
            Text(subtitle ?? '${o.items.length} item${o.items.length == 1 ? '' : 's'} · ${egp(o.total)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(12, color: AppColors.muted)),
            Text(shortDate(o.createdAt), style: ui(11.5, color: AppColors.muted)),
          ])),
          statusChip(o),
        ]),
        if (!o.cancelled) ...[
          const SizedBox(height: 10),
          ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: pct, minHeight: 5, backgroundColor: AppColors.border, color: AppColors.forest)),
        ],
      ]),
    );
  }
}

/// Mockup 10 — Track your order (live from orders/{id}).
class TrackOrderScreen extends StatelessWidget {
  final String orderId;
  const TrackOrderScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context) {
    final s = context.read<SessionProvider>();
    return DocView<AppOrder>(
      title: 'Track Your Order',
      stream: s.db.order(orderId),
      parse: (snap) => AppOrder.fromDoc(snap),
      builder: (context, o) {
        final cat = context.watch<CatalogProvider>();
        final storeId = o.storeIds.isNotEmpty ? o.storeIds.first : '';
        final store = cat.store(storeId);
        final craftsman = o.craftsmanId.isNotEmpty ? cat.people.where((p) => p.id == o.craftsmanId).firstOrNull : null;
        final waiting = o.cancelled || o.delivered
            ? null
            : OrderStatus.actorFor(o.status) == 'store'
                ? 'Waiting for ${store?.name ?? 'the store'} to ${o.status == 0 ? 'confirm your order' : 'hand the fabric to the craftsman'}'
                : 'Waiting for ${o.craftsmanName.isEmpty ? 'the craftsman' : o.craftsmanName} · next: ${OrderStatus.steps[o.status + 1]}';
        return Scaffold(
          appBar: simpleBar(context, 'Track Your Order'),
          body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            Row(children: [Expanded(child: Text('Order #${o.shortId}', style: ui(15, weight: FontWeight.w800))), statusChip(o)]),
            if (waiting != null) Container(
              margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.forest100, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [const Icon(Icons.hourglass_top_rounded, size: 18, color: AppColors.forest), const SizedBox(width: 8), Expanded(child: Text(waiting, style: ui(12.5, weight: FontWeight.w700, color: AppColors.forest)))]),
            ),
            const SizedBox(height: 16),
            OrderTimeline(o),
            const SizedBox(height: 14),
            RouteMap(progress: o.cancelled ? 0 : o.status / OrderStatus.last),
            const SizedBox(height: 12),
            Panel(child: Row(children: [
              if (craftsman != null) ClipOval(child: AppImage(craftsman.photo, width: 46, height: 46)) else const IconTile(Icons.handyman_outlined, size: 46),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Your craftsman', style: ui(11, color: AppColors.muted)),
                Text(craftsman?.name ?? 'Not assigned yet', style: ui(14, weight: FontWeight.w800)),
                if (craftsman != null) RatingLine(craftsman.rating, count: craftsman.jobs, size: 11) else Text('${store?.name ?? 'The store'} will assign one', style: ui(11.5, color: AppColors.muted)),
              ])),
              IconButton(tooltip: 'Copy store phone number', icon: const Icon(Icons.call_outlined, color: AppColors.forest), onPressed: () async {
                await Clipboard.setData(ClipboardData(text: store?.phone ?? ''));
                if (context.mounted) showSnack(context, 'Phone number ${store?.phone ?? ''} copied');
              }),
            ])),
            const SizedBox(height: 12),
            ChatThread(
              messages: o.messages, me: 'customer', emptyText: 'Ask the store or your craftsman anything about this order.',
              onSend: (t) => s.db.sendOrderMessage(o, ChatMessage(from: 'customer', name: s.displayName, text: t, at: DateTime.now())),
            ),
            const SizedBox(height: 12),
            OrderItemsPanel(o),
            if (o.active && o.status <= 1) ...[
              const SizedBox(height: 14),
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                onPressed: () => _cancel(context, s, o), child: const Text('Cancel order'),
              ),
            ],
            if (o.delivered && !o.reviewed) ...[
              const SizedBox(height: 14),
              FilledButton.icon(onPressed: () => _review(context, s, o), icon: const Icon(Icons.star_outline_rounded), label: const Text('Rate your experience')),
            ],
          ]),
        );
      },
    );
  }

  Future<void> _cancel(BuildContext context, SessionProvider s, AppOrder o) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Cancel this order?'), content: const Text('Fabric will be returned to the store’s stock. This cannot be undone.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep it')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cancel order', style: TextStyle(color: AppColors.error)))],
    ));
    if (ok != true) return;
    try { await s.db.cancelOrder(o, by: Roles.customer); if (context.mounted) showSnack(context, 'Order cancelled'); } catch (e) { if (context.mounted) showSnack(context, AuthService.message(e), error: true); }
  }

  void _review(BuildContext context, SessionProvider s, AppOrder o) {
    var rating = 5;
    final text = TextEditingController();
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: AppColors.bg, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('How did it go?', style: ui(18, weight: FontWeight.w800)),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(5, (i) => IconButton(
            tooltip: '${i + 1} stars', iconSize: 36, onPressed: () => set(() => rating = i + 1),
            icon: Icon(i < rating ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.gold),
          ))),
          TextField(controller: text, maxLines: 3, decoration: const InputDecoration(hintText: 'Fabric quality, craftsmanship, delivery…')),
          const SizedBox(height: 12),
          FilledButton(onPressed: () async {
            if (text.text.trim().length < 4) { showSnack(ctx, 'Please write a few words.', error: true); return; }
            try {
              await s.db.addReview(uid: s.uid, name: s.displayName, order: o, rating: rating, text: text.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) showSnack(context, 'Thanks! Your review is live on the store page.');
            } catch (e) {
              if (ctx.mounted) showSnack(ctx, AuthService.message(e), error: true);
            }
          }, child: const Text('Submit review')),
        ]),
      )),
    );
  }
}
