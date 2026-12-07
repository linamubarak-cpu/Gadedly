import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/firebase_services.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';
import '../../widgets/ui.dart';
import '../craftsmen_screen.dart';
import '../notifications_screen.dart';
import '../orders_screen.dart';
import '../profile_screen.dart' show BookingRow;
import 'biz_common.dart';

void _openOrder(BuildContext c, String id) => Navigator.push(c, fadeRoute(CraftsmanJobScreen(orderId: id)));
void _openBooking(BuildContext c, String id) => Navigator.push(c, fadeRoute(ProviderBookingScreen(bookingId: id)));

/// Mockup 13 — Craftsman business app.
class CraftsmanShell extends StatelessWidget {
  const CraftsmanShell({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.read<SessionProvider>();
    return ChangeNotifierProvider(
      create: (_) => BizData(s.db, Roles.craftsman, s.linkedId),
      child: BizShell(alertsTab: 3, tabs: [
        (Icons.home_outlined, Icons.home_rounded, 'Home', const _CraftsmanHome()),
        (Icons.work_outline_rounded, Icons.work_rounded, 'Jobs', const _JobsTab()),
        (Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'Calendar', BookingsCalendarScreen(asTab: true, onOpen: (c, b) => _openBooking(c, b.id))),
        (Icons.notifications_none_rounded, Icons.notifications_rounded, 'Alerts', bizNotifications(onOpen: (c, n) {
          if (n.ref.isEmpty) return;
          isBookingNote(n) ? _openBooking(c, n.ref) : _openOrder(c, n.ref);
        })),
        (Icons.person_outline_rounded, Icons.person_rounded, 'Profile', const _CraftsmanProfile()),
      ]),
    );
  }
}

Person? _me(BuildContext context) {
  final id = context.read<SessionProvider>().linkedId;
  return context.watch<CatalogProvider>().people.where((p) => p.id == id).firstOrNull;
}

class _CraftsmanHome extends StatelessWidget {
  const _CraftsmanHome();
  @override
  Widget build(BuildContext context) {
    final me = _me(context);
    final data = context.watch<BizData>();
    final shell = BizShell.of(context);
    final completed = (me?.jobs ?? 0) + data.deliveredOrders.length + data.completed.length;
    final active = data.activeOrders.length + data.accepted.length;
    // Recent requests: visit requests + assigned orders, newest first
    final recent = <(DateTime, Widget)>[
      for (final b in data.bookings.take(5)) (b.createdAt, _RequestTile(title: b.note.isEmpty ? 'Home visit' : b.note, subtitle: '${b.customerName} · ${egp(b.price)} · ${b.date}', chip: bookingChip(b.status), icon: Icons.event_note_outlined, onTap: () => _openBooking(context, b.id))),
      for (final o in data.orders.take(5)) (o.createdAt, _RequestTile(title: o.items.map((i) => i.name).join(', '), subtitle: '${o.customerName} · Order #${o.shortId}', chip: statusChip(o), icon: Icons.chair_outlined, onTap: () => _openOrder(context, o.id))),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    final unreadMsgs = data.orders.where((o) => o.messages.isNotEmpty && o.messages.last.from == 'customer').length + data.bookings.where((b) => b.messages.isNotEmpty && b.messages.last.from == 'customer').length;
    return Scaffold(
      body: SafeArea(child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        BizHeader(
          avatar: me == null ? const IconTile(Icons.handyman_outlined, size: 50) : ClipOval(child: AppImage(me.photo, width: 50, height: 50)),
          title: me?.name ?? 'Craftsman', subtitle: me?.role ?? 'Upholstery Specialist',
          extra: me == null ? null : RatingLine(me.rating, count: me.jobs, size: 11.5), alertsTab: 3,
        ),
        if (data.error != null) Padding(padding: const EdgeInsets.all(20), child: Text(data.error!, style: ui(13, color: AppColors.error))),
        Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 0), child: Row(children: [
          Expanded(child: KpiCard(label: 'Completed Jobs', value: '$completed', icon: Icons.task_alt_rounded, delta: '${data.deliveredOrders.length + data.completed.length} on Gadedly')),
          const SizedBox(width: 10),
          Expanded(child: KpiCard(label: 'Active Jobs', value: '$active', icon: Icons.construction_rounded, dark: true, delta: '${data.requested.length} new requests')),
        ])),
        Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 0), child: Row(children: [
          QuickAction(Icons.photo_library_outlined, 'Portfolio', () => Navigator.push(context, fadeRoute(ChangeNotifierProvider.value(value: data, child: const _PortfolioScreen())))),
          QuickAction(Icons.calendar_month_outlined, 'Calendar', () => shell?.go(2)),
          QuickAction(Icons.chat_bubble_outline_rounded, 'Messages', badge: unreadMsgs, () => Navigator.push(context, fadeRoute(ChangeNotifierProvider.value(value: data,
              child: MessagesScreen(openOrder: (c, o) => _openOrder(c, o.id), openBooking: (c, b) => _openBooking(c, b.id)))))),
          QuickAction(Icons.account_balance_wallet_outlined, 'Earnings', () => Navigator.push(context, fadeRoute(ChangeNotifierProvider.value(value: data, child: const EarningsScreen(includeOrders: true))))),
        ])),
        SectionTitle('Recent Requests', action: 'View All', onAction: () => shell?.go(1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: data.loading
              ? const Shimmer(height: 80)
              : recent.isEmpty
                  ? Panel(child: Text('No requests yet. Visit requests from customers and jobs assigned by stores appear here.', style: ui(13, color: AppColors.muted)))
                  : Column(children: [for (final r in recent.take(6)) r.$2]),
        ),
      ])),
    );
  }
}

class _RequestTile extends StatelessWidget {
  final String title, subtitle;
  final Widget chip;
  final IconData icon;
  final VoidCallback onTap;
  const _RequestTile({required this.title, required this.subtitle, required this.chip, required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) => Panel(
        margin: const EdgeInsets.only(bottom: 8), onTap: onTap, padding: const EdgeInsets.all(12),
        child: Row(children: [
          IconTile(icon, bg: AppColors.tintBeige, fg: AppColors.cognac600, size: 40),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(13.5, weight: FontWeight.w800)),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(12, color: AppColors.muted)),
          ])),
          const SizedBox(width: 8),
          chip,
        ]),
      );
}

class _JobsTab extends StatefulWidget {
  const _JobsTab();
  @override
  State<_JobsTab> createState() => _JobsTabState();
}

class _JobsTabState extends State<_JobsTab> {
  String _tab = 'Orders';
  @override
  Widget build(BuildContext context) {
    final data = context.watch<BizData>();
    return Scaffold(
      appBar: AppBar(title: const Text('Jobs')),
      body: Column(children: [
        PillChips(options: [
          'Orders', 'Visit requests', 'Completed',
        ], selected: _tab, onSelected: (t) => setState(() => _tab = t)),
        const SizedBox(height: 12),
        Expanded(child: data.loading ? const Center(child: CircularProgressIndicator()) : switch (_tab) {
          'Visit requests' => data.bookings.where((b) => b.open).isEmpty
              ? const EmptyState(icon: Icons.event_note_outlined, title: 'No visit requests', text: 'Customers book you from the “Book a Craftsman” screen.')
              : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [for (final b in data.bookings.where((b) => b.open)) BookingRow(b, showCustomer: true, onTap: () => _openBooking(context, b.id))]),
          'Completed' => (data.deliveredOrders.isEmpty && data.completed.isEmpty)
              ? const EmptyState(icon: Icons.task_alt_rounded, title: 'Nothing completed yet', text: 'Delivered orders and completed visits are listed here.')
              : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
                  for (final o in data.deliveredOrders) OrderRow(o, subtitle: o.customerName, onTap: () => _openOrder(context, o.id)),
                  for (final b in data.completed) BookingRow(b, showCustomer: true, onTap: () => _openBooking(context, b.id)),
                ]),
          _ => data.activeOrders.isEmpty
              ? const EmptyState(icon: Icons.chair_outlined, title: 'No active jobs', text: 'When a store assigns you an order, it appears here.')
              : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [for (final o in data.activeOrders) OrderRow(o, subtitle: '${o.customerName} · ${o.address}', onTap: () => _openOrder(context, o.id))]),
        }),
      ]),
    );
  }
}

/// Craftsman view of an assigned order: move it from pickup to delivered, message the customer.
class CraftsmanJobScreen extends StatelessWidget {
  final String orderId;
  const CraftsmanJobScreen({super.key, required this.orderId});
  @override
  Widget build(BuildContext context) {
    final s = context.read<SessionProvider>();
    return DocView<AppOrder>(
      title: 'Job',
      stream: s.db.order(orderId),
      parse: (snap) => AppOrder.fromDoc(snap),
      builder: (context, o) {
        final myTurn = o.active && OrderStatus.actorFor(o.status) == 'craftsman';
        return Scaffold(
          appBar: simpleBar(context, 'Job · Order #${o.shortId}'),
          body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(backgroundColor: AppColors.cognac100, child: Text(o.customerName.isEmpty ? '?' : o.customerName[0], style: ui(15, weight: FontWeight.w800, color: AppColors.cognac600))),
                const SizedBox(width: 10),
                Expanded(child: Text(o.customerName, style: ui(15, weight: FontWeight.w800))),
                statusChip(o),
              ]),
              const SizedBox(height: 8),
              Row(children: [const Icon(Icons.location_on_outlined, size: 16, color: AppColors.muted), const SizedBox(width: 6), Expanded(child: Text(o.address, style: ui(12.5)))]),
              Row(children: [const Icon(Icons.phone_outlined, size: 16, color: AppColors.muted), const SizedBox(width: 6), Text(o.phone, style: ui(12.5))]),
            ])),
            const SizedBox(height: 12),
            if (myTurn)
              FilledButton.icon(
                onPressed: () async {
                  try { await s.db.advanceOrder(o); if (context.mounted) showSnack(context, '${OrderStatus.steps[o.status + 1]} — customer notified'); }
                  catch (e) { if (context.mounted) showSnack(context, AuthService.message(e), error: true); }
                },
                icon: const Icon(Icons.arrow_forward_rounded), label: Text(OrderStatus.nextAction(o.status)),
              )
            else if (o.active)
              Panel(color: AppColors.warningBg, child: Text('Waiting for the store to ${o.status == 0 ? 'confirm the order' : 'cut the fabric and hand it to you'}.', style: ui(12.5, weight: FontWeight.w700, color: AppColors.warning))),
            const SizedBox(height: 14),
            Text('Progress', style: ui(14, weight: FontWeight.w800)),
            const SizedBox(height: 10),
            OrderTimeline(o),
            const SizedBox(height: 8),
            OrderItemsPanel(o),
            const SizedBox(height: 12),
            ChatThread(messages: o.messages, me: 'provider', emptyText: 'Message ${o.customerName} — e.g. confirm the pickup time.',
                onSend: (t) => s.db.sendOrderMessage(o, ChatMessage(from: 'provider', name: s.displayName, text: t, at: DateTime.now()))),
          ]),
        );
      },
    );
  }
}

class _PortfolioScreen extends StatefulWidget {
  const _PortfolioScreen();
  @override
  State<_PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends State<_PortfolioScreen> {
  final _quote = TextEditingController(), _skills = TextEditingController(), _from = TextEditingController(), _to = TextEditingController(), _dur = TextEditingController();
  bool _filled = false, _saving = false;
  @override
  void dispose() { for (final c in [_quote, _skills, _from, _to, _dur]) { c.dispose(); } super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final me = _me(context);
    final data = context.watch<BizData>();
    if (me != null && !_filled) {
      _filled = true;
      _quote.text = me.quote; _skills.text = me.skills.join(', '); _from.text = '${me.priceFrom}'; _to.text = '${me.priceTo}'; _dur.text = me.duration;
    }
    final work = [for (final o in data.deliveredOrders) ...o.items];
    return Scaffold(
      appBar: simpleBar(context, 'Portfolio'),
      body: me == null ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        Text('Completed work', style: ui(14, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (work.isEmpty) Text('Pieces you deliver on Gadedly are added here automatically.', style: ui(12.5, color: AppColors.muted))
        else SizedBox(height: 96, child: ListView.separated(
          scrollDirection: Axis.horizontal, itemCount: work.length, separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => ClipRRect(borderRadius: BorderRadius.circular(12), child: AppImage(work[i].image, width: 96, height: 96)),
        )),
        const SizedBox(height: 18),
        Text('Public profile', style: ui(14, weight: FontWeight.w800)),
        Text('This is what customers see on the “Book a Craftsman” screen.', style: ui(12, color: AppColors.muted)),
        const SizedBox(height: 10),
        TextField(controller: _quote, maxLines: 2, decoration: const InputDecoration(labelText: 'Your motto')),
        const SizedBox(height: 10),
        TextField(controller: _skills, decoration: const InputDecoration(labelText: 'Skills (comma separated)')),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: TextField(controller: _from, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price from (EGP)'))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: _to, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price to (EGP)'))),
        ]),
        const SizedBox(height: 10),
        TextField(controller: _dur, decoration: const InputDecoration(labelText: 'Typical duration (days)', hintText: 'e.g. 2-3')),
        const SizedBox(height: 16),
        FilledButton(onPressed: _saving ? null : () async {
          final from = int.tryParse(_from.text.trim()), to = int.tryParse(_to.text.trim());
          if (from == null || to == null || to < from) { showSnack(context, 'Enter a valid price range.', error: true); return; }
          setState(() => _saving = true);
          try {
            await context.read<SessionProvider>().db.updatePerson(me.id, {
              'quote': _quote.text.trim(), 'skills': _skills.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
              'priceFrom': from, 'priceTo': to, 'duration': _dur.text.trim(),
            });
            if (context.mounted) showSnack(context, 'Profile updated');
          } catch (e) {
            if (context.mounted) showSnack(context, AuthService.message(e), error: true);
          } finally {
            if (mounted) setState(() => _saving = false);
          }
        }, child: const Text('Save profile')),
      ]),
    );
  }
}

class _CraftsmanProfile extends StatelessWidget {
  const _CraftsmanProfile();
  @override
  Widget build(BuildContext context) {
    final me = _me(context);
    final data = context.watch<BizData>();
    return BizProfileScreen(
      avatar: me == null ? const IconTile(Icons.handyman_outlined, size: 58) : ClipOval(child: AppImage(me.photo, width: 58, height: 58)),
      title: me?.name ?? 'Craftsman', roleLabel: 'Craftsman',
      extra: [
        (Icons.photo_library_outlined, 'Portfolio & pricing', () => Navigator.push(context, fadeRoute(ChangeNotifierProvider.value(value: data, child: const _PortfolioScreen())))),
        (Icons.account_balance_wallet_outlined, 'Earnings', () => Navigator.push(context, fadeRoute(ChangeNotifierProvider.value(value: data, child: const EarningsScreen(includeOrders: true))))),
        (Icons.visibility_outlined, 'See how customers find you', () => Navigator.push(context, fadeRoute(const CraftsmenScreen()))),
      ],
    );
  }
}
