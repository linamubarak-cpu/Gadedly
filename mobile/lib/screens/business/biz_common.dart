import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/firebase_services.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/order_widgets.dart';
import '../../widgets/ui.dart';
import '../notifications_screen.dart';

/// Live orders + bookings for the signed-in business (store, craftsman or designer).
class BizData extends ChangeNotifier {
  final DbService db;
  final String role, linkedId;
  BizData(this.db, this.role, this.linkedId) {
    if (role == Roles.store) {
      _subs.add(db.ordersForStore(linkedId).listen((v) { orders = v; _ordersLoaded = true; notifyListeners(); }, onError: _fail));
      _bookingsLoaded = true;
    } else {
      if (role == Roles.craftsman) {
        _subs.add(db.ordersForCraftsman(linkedId).listen((v) { orders = v; _ordersLoaded = true; notifyListeners(); }, onError: _fail));
      } else {
        _ordersLoaded = true;
      }
      _subs.add(db.bookingsForProvider(linkedId).listen((v) { bookings = v; _bookingsLoaded = true; notifyListeners(); }, onError: _fail));
    }
  }

  List<AppOrder> orders = [];
  List<Booking> bookings = [];
  String? error;
  bool _ordersLoaded = false, _bookingsLoaded = false;
  final _subs = <StreamSubscription>[];
  bool get loading => !(_ordersLoaded && _bookingsLoaded) && error == null;

  void _fail(Object e) { error = AuthService.message(e); notifyListeners(); }

  List<AppOrder> get activeOrders => orders.where((o) => o.active).toList();
  List<AppOrder> get deliveredOrders => orders.where((o) => o.delivered).toList();
  List<Booking> get requested => bookings.where((b) => b.status == 'Requested').toList();
  List<Booking> get accepted => bookings.where((b) => b.status == 'Accepted').toList();
  List<Booking> get completed => bookings.where((b) => b.status == 'Completed').toList();

  @override
  void dispose() {
    for (final s in _subs) { s.cancel(); }
    super.dispose();
  }
}

/// Bottom-nav shell used by all three business apps.
class BizShell extends StatefulWidget {
  final List<(IconData, IconData, String, Widget)> tabs;
  final int alertsTab;
  const BizShell({super.key, required this.tabs, required this.alertsTab});
  static _BizShellState? of(BuildContext c) => c.findAncestorStateOfType<_BizShellState>();
  @override
  State<BizShell> createState() => _BizShellState();
}

class _BizShellState extends State<BizShell> {
  int index = 0;
  void go(int i) => setState(() => index = i);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<CatalogProvider>().start());
  }

  @override
  Widget build(BuildContext context) {
    final unread = context.select<SessionProvider, int>((s) => s.unread);
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) { if (!didPop) go(0); },
      child: Scaffold(
        body: IndexedStack(index: index, children: [for (final t in widget.tabs) t.$4]),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
          child: SafeArea(child: SizedBox(height: 64, child: Row(children: [
            for (var i = 0; i < widget.tabs.length; i++) Expanded(child: Semantics(
              selected: i == index, button: true, label: widget.tabs[i].$3,
              child: InkWell(
                onTap: () => go(i),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 260), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                    decoration: BoxDecoration(color: i == index ? AppColors.forest100 : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                    child: Badge(
                      isLabelVisible: i == widget.alertsTab && unread > 0, label: Text('$unread'), backgroundColor: AppColors.cognac,
                      child: Icon(i == index ? widget.tabs[i].$2 : widget.tabs[i].$1, size: 22, color: i == index ? AppColors.forest : AppColors.muted),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(widget.tabs[i].$3, style: ui(10.5, weight: i == index ? FontWeight.w800 : FontWeight.w600, color: i == index ? AppColors.forest : AppColors.muted)),
                ]),
              ),
            )),
          ]))),
        ),
      ),
    );
  }
}

/// Dashboard header: avatar/logo, name, subtitle and a notifications bell.
class BizHeader extends StatelessWidget {
  final Widget avatar;
  final String title, subtitle;
  final Widget? extra;
  final int alertsTab;
  const BizHeader({super.key, required this.avatar, required this.title, required this.subtitle, this.extra, required this.alertsTab});
  @override
  Widget build(BuildContext context) {
    final unread = context.select<SessionProvider, int>((s) => s.unread);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 8, 6),
      child: Row(children: [
        avatar,
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(16, weight: FontWeight.w800)),
          Text(subtitle, style: ui(12.5, color: AppColors.muted)),
          if (extra != null) extra!,
        ])),
        BadgeIcon(icon: Icons.notifications_none_rounded, count: unread, label: 'Notifications', onTap: () => BizShell.of(context)?.go(alertsTab)),
      ]),
    );
  }
}

class KpiCard extends StatelessWidget {
  final String label, value;
  final String? delta;
  final IconData icon;
  final bool dark;
  const KpiCard({super.key, required this.label, required this.value, required this.icon, this.delta, this.dark = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: dark ? AppColors.forest : Colors.white, borderRadius: BorderRadius.circular(AppRadius.lg), border: dark ? null : Border.all(color: AppColors.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(label, style: ui(12, color: dark ? Colors.white70 : AppColors.muted, weight: FontWeight.w700))),
            Icon(icon, size: 18, color: dark ? AppColors.cognac : AppColors.forest),
          ]),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 600),
            builder: (_, v, __) => Opacity(opacity: v, child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(21, weight: FontWeight.w800, color: dark ? Colors.white : AppColors.ink))),
          ),
          if (delta != null) Text(delta!, style: ui(11.5, weight: FontWeight.w700, color: dark ? AppColors.cognac : AppColors.success)),
        ]),
      );
}

class QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
  const QuickAction(this.icon, this.label, this.onTap, {super.key, this.badge = 0});
  @override
  Widget build(BuildContext context) => Expanded(child: Pressable(
        onTap: onTap,
        child: Column(children: [
          SizedBox(
            width: 54, height: 54,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
                child: Icon(icon, color: AppColors.forest),
              )),
              if (badge > 0) Positioned(
                top: -6, right: -6,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20), height: 20, padding: const EdgeInsets.symmetric(horizontal: 5), alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.cognac, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.bg, width: 2)),
                  child: Text(badge > 99 ? '99+' : '$badge', style: ui(10, weight: FontWeight.w800, color: Colors.white)),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 6),
          Text(label, textAlign: TextAlign.center, style: ui(11.5, weight: FontWeight.w700)),
        ]),
      ));
}

/// Agenda of bookings grouped by day.
class BookingsCalendarScreen extends StatelessWidget {
  final void Function(BuildContext, Booking) onOpen;
  final bool asTab;
  const BookingsCalendarScreen({super.key, required this.onOpen, this.asTab = false});
  @override
  Widget build(BuildContext context) {
    final data = context.watch<BizData>();
    final upcoming = data.bookings.where((b) => b.open).toList();
    final groups = <String, List<Booking>>{};
    for (final b in upcoming) { (groups[b.date] ??= []).add(b); }
    return Scaffold(
      appBar: asTab ? AppBar(title: const Text('Calendar')) : simpleBar(context, 'Calendar'),
      body: data.loading
          ? const Center(child: CircularProgressIndicator())
          : groups.isEmpty
              ? const EmptyState(icon: Icons.calendar_month_outlined, title: 'Nothing scheduled', text: 'Accepted and requested appointments will appear here by day.')
              : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                  for (final e in groups.entries) ...[
                    Padding(padding: const EdgeInsets.only(top: 10, bottom: 6), child: Text(e.key, style: ui(14, weight: FontWeight.w800, color: AppColors.forest))),
                    for (final b in e.value..sort((x, y) => x.slot.compareTo(y.slot))) Panel(
                      margin: const EdgeInsets.only(bottom: 8), onTap: () => onOpen(context, b),
                      child: Row(children: [
                        SizedBox(width: 72, child: Text(b.slot, style: ui(13, weight: FontWeight.w800))),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(b.customerName, style: ui(13.5, weight: FontWeight.w700)),
                          if (b.note.isNotEmpty) Text(b.note, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(12, color: AppColors.muted)),
                        ])),
                        bookingChip(b.status),
                      ]),
                    ),
                  ],
                ]),
    );
  }
}

/// Earnings from completed bookings and delivered orders.
class EarningsScreen extends StatelessWidget {
  final bool includeOrders;
  const EarningsScreen({super.key, required this.includeOrders});
  @override
  Widget build(BuildContext context) {
    final data = context.watch<BizData>();
    final rows = <(String, String, double, DateTime)>[
      for (final b in data.completed) (b.customerName, '${b.kind == 'designer' ? 'Consultation' : 'Visit'} · ${b.date}', b.price.toDouble(), b.createdAt),
      if (includeOrders) for (final o in data.deliveredOrders) (o.customerName, 'Order #${o.shortId}', o.craftsmanEarning.roundToDouble(), o.createdAt),
    ]..sort((a, b) => b.$4.compareTo(a.$4));
    final total = rows.fold(0.0, (s, r) => s + r.$3);
    final pending = data.accepted.fold(0.0, (s, b) => s + b.price) + (includeOrders ? data.activeOrders.fold(0.0, (s, o) => s + o.craftsmanEarning.roundToDouble()) : 0);
    return Scaffold(
      appBar: simpleBar(context, 'Earnings'),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        Row(children: [
          Expanded(child: KpiCard(label: 'Earned', value: egp(total), icon: Icons.account_balance_wallet_outlined, dark: true)),
          const SizedBox(width: 10),
          Expanded(child: KpiCard(label: 'Upcoming', value: egp(pending), icon: Icons.schedule_rounded)),
        ]),
        const SizedBox(height: 16),
        Text('History', style: ui(15, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (rows.isEmpty) Text('Completed work will show up here.', style: ui(13, color: AppColors.muted)),
        for (final r in rows) Panel(margin: const EdgeInsets.only(bottom: 8), child: Row(children: [
          const IconTile(Icons.payments_outlined, size: 36),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(r.$1, style: ui(13.5, weight: FontWeight.w800)), Text(r.$2, style: ui(12, color: AppColors.muted))])),
          Text('+${egp(r.$3)}', style: ui(13.5, weight: FontWeight.w800, color: AppColors.success)),
        ])),
        const SizedBox(height: 8),
        Text('Amounts are demo figures — payouts are not processed in this app.', style: ui(11.5, color: AppColors.muted)),
      ]),
    );
  }
}

/// All conversations (orders and bookings that have messages).
class MessagesScreen extends StatelessWidget {
  final void Function(BuildContext, AppOrder) openOrder;
  final void Function(BuildContext, Booking) openBooking;
  const MessagesScreen({super.key, required this.openOrder, required this.openBooking});
  @override
  Widget build(BuildContext context) {
    final data = context.watch<BizData>();
    final threads = <(String, String, DateTime, VoidCallback)>[
      for (final o in data.orders.where((o) => o.messages.isNotEmpty)) (o.customerName, 'Order #${o.shortId} · ${o.messages.last.text}', o.messages.last.at, () => openOrder(context, o)),
      for (final b in data.bookings.where((b) => b.messages.isNotEmpty)) (b.customerName, '${b.date} · ${b.messages.last.text}', b.messages.last.at, () => openBooking(context, b)),
    ]..sort((a, b) => b.$3.compareTo(a.$3));
    return Scaffold(
      appBar: simpleBar(context, 'Messages'),
      body: threads.isEmpty
          ? const EmptyState(icon: Icons.chat_bubble_outline_rounded, title: 'No conversations yet', text: 'When customers message you about an order or booking, it shows up here.')
          : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
              for (final t in threads) Panel(margin: const EdgeInsets.only(bottom: 8), onTap: t.$4, child: Row(children: [
                CircleAvatar(backgroundColor: AppColors.cognac100, child: Text(t.$1.isEmpty ? '?' : t.$1[0], style: ui(15, weight: FontWeight.w800, color: AppColors.cognac600))),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.$1, style: ui(13.5, weight: FontWeight.w800)),
                  Text(t.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(12, color: AppColors.muted)),
                ])),
                Text(timeAgo(t.$3), style: ui(11, color: AppColors.muted)),
              ])),
            ]),
    );
  }
}

/// Booking detail for craftsmen and designers: accept / decline / complete, designer recommendations, messages.
class ProviderBookingScreen extends StatelessWidget {
  final String bookingId;
  const ProviderBookingScreen({super.key, required this.bookingId});

  @override
  Widget build(BuildContext context) {
    final s = context.read<SessionProvider>();
    return DocView<Booking>(
      title: 'Booking',
      stream: s.db.booking(bookingId),
      parse: (snap) => Booking.fromDoc(snap),
      builder: (context, b) {
        final cat = context.watch<CatalogProvider>();
        final recs = b.recommendations.map(cat.product).whereType<Product>().toList();
        Future<void> setStatus(String st) async {
          try { await s.db.setBookingStatus(b, st, byRole: s.role); if (context.mounted) showSnack(context, 'Booking ${st.toLowerCase()} — customer notified'); }
          catch (e) { if (context.mounted) showSnack(context, AuthService.message(e), error: true); }
        }
        return Scaffold(
          appBar: simpleBar(context, b.kind == 'designer' ? 'Consultation' : 'Visit request'),
          body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(backgroundColor: AppColors.cognac100, child: Text(b.customerName.isEmpty ? '?' : b.customerName[0], style: ui(15, weight: FontWeight.w800, color: AppColors.cognac600))),
                const SizedBox(width: 10),
                Expanded(child: Text(b.customerName, style: ui(16, weight: FontWeight.w800))),
                bookingChip(b.status),
              ]),
              const SizedBox(height: 8),
              KeyValue('When', '${b.date}, ${b.slot}'),
              KeyValue('Fee', egp(b.price)),
              KeyValue('Requested', shortDate(b.createdAt)),
              if (b.note.isNotEmpty) ...[const SizedBox(height: 6), Text('“${b.note}”', style: ui(13, color: AppColors.ink2).copyWith(fontStyle: FontStyle.italic))],
            ])),
            const SizedBox(height: 12),
            if (b.status == 'Requested') Row(children: [
              Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: AppColors.error), onPressed: () => setStatus('Declined'), child: const Text('Decline'))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(onPressed: () => setStatus('Accepted'), child: const Text('Accept'))),
            ]),
            if (b.status == 'Accepted') FilledButton.icon(onPressed: () => setStatus('Completed'), icon: const Icon(Icons.task_alt_rounded), label: const Text('Mark as completed')),
            if (b.kind == 'designer' && (b.status == 'Accepted' || b.status == 'Completed')) ...[
              const SizedBox(height: 12),
              Panel(color: AppColors.tintBlue, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: Text('Your recommendations', style: ui(14, weight: FontWeight.w800))), TextButton(onPressed: () => _recommend(context, s, b), child: Text(b.response.isEmpty ? 'Write' : 'Edit'))]),
                Text(b.response.isEmpty ? 'Suggest fabrics and give professional advice — the customer is notified instantly.' : b.response, style: ui(13, color: AppColors.ink2, height: 1.5)),
                if (recs.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: recs.map((p) => Chip(avatar: ClipOval(child: AppImage(p.image, width: 24, height: 24)), label: Text(p.name, style: ui(12, weight: FontWeight.w700)), backgroundColor: Colors.white)).toList()),
                ],
              ])),
            ],
            const SizedBox(height: 12),
            ChatThread(messages: b.messages, me: 'provider', emptyText: 'Message ${b.customerName} to confirm details.',
                onSend: (t) => s.db.sendBookingMessage(b, ChatMessage(from: 'provider', name: b.providerName, text: t, at: DateTime.now()))),
          ]),
        );
      },
    );
  }

  void _recommend(BuildContext context, SessionProvider s, Booking b) {
    final text = TextEditingController(text: b.response);
    final picked = {...b.recommendations};
    final fabrics = context.read<CatalogProvider>().fabrics;
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: AppColors.bg, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Recommendations for ${b.customerName}', style: ui(17, weight: FontWeight.w800)),
          const SizedBox(height: 10),
          TextField(controller: text, maxLines: 4, decoration: const InputDecoration(hintText: 'e.g. Keep walls warm white, reupholster the sofa in sage weave, add a velvet accent chair…')),
          const SizedBox(height: 12),
          Text('Suggest fabrics (${picked.length})', style: ui(13.5, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          SizedBox(height: 92, child: ListView.separated(
            scrollDirection: Axis.horizontal, itemCount: fabrics.length, separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final f = fabrics[i], on = picked.contains(f.id);
              return GestureDetector(
                onTap: () => set(() => on ? picked.remove(f.id) : picked.add(f.id)),
                child: SizedBox(width: 70, child: Column(children: [
                  AnimatedContainer(duration: const Duration(milliseconds: 180), width: 62, height: 62,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? AppColors.forest : AppColors.border, width: on ? 3 : 1)),
                      clipBehavior: Clip.antiAlias, child: Stack(fit: StackFit.expand, children: [AppImage(f.image), if (on) Container(color: fade(AppColors.forest, .35), child: const Icon(Icons.check_rounded, color: Colors.white))])),
                  const SizedBox(height: 3),
                  Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(9.5, weight: FontWeight.w600)),
                ])),
              );
            },
          )),
          const SizedBox(height: 14),
          FilledButton(onPressed: () async {
            if (text.text.trim().length < 5) { showSnack(ctx, 'Please write your advice first.', error: true); return; }
            try {
              await s.db.sendRecommendation(b, text.text.trim(), picked.toList());
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) showSnack(context, 'Recommendations sent to ${b.customerName}');
            } catch (e) {
              if (ctx.mounted) showSnack(ctx, AuthService.message(e), error: true);
            }
          }, child: const Text('Send to customer')),
        ]),
      )),
    );
  }
}

/// Profile tab for business accounts.
class BizProfileScreen extends StatelessWidget {
  final Widget avatar;
  final String title, roleLabel;
  final List<(IconData, String, VoidCallback)> extra;
  const BizProfileScreen({super.key, required this.avatar, required this.title, required this.roleLabel, this.extra = const []});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        Panel(child: Row(children: [
          avatar,
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ui(17, weight: FontWeight.w800)),
            Text(s.user?.email ?? '', style: ui(12.5, color: AppColors.muted)),
            const SizedBox(height: 4),
            Chip2(roleLabel, bg: AppColors.forest100, fg: AppColors.forest),
          ])),
        ])),
        const SizedBox(height: 14),
        Panel(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [
          for (final e in extra) ListTile(onTap: e.$3, leading: Icon(e.$1, color: AppColors.ink2), title: Text(e.$2, style: ui(14, weight: FontWeight.w700)), trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.muted)),
          ListTile(
            leading: const Icon(Icons.lock_reset_rounded, color: AppColors.ink2), title: Text('Reset password', style: ui(14, weight: FontWeight.w700)),
            onTap: () async {
              try { await s.auth.resetPassword(s.user!.email!); if (context.mounted) showSnack(context, 'Reset link sent to ${s.user!.email}'); }
              catch (e) { if (context.mounted) showSnack(context, AuthService.message(e), error: true); }
            },
          ),
        ])),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.errorBg, width: 1.5)),
          onPressed: () => s.auth.logout(), icon: const Icon(Icons.logout_rounded), label: const Text('Log out'),
        ),
        const SizedBox(height: 10),
        Text('Business account · demo', textAlign: TextAlign.center, style: ui(11.5, color: AppColors.muted)),
      ]),
    );
  }
}

/// Notifications tab for business apps.
Widget bizNotifications({required void Function(BuildContext, AppNotification) onOpen}) => NotificationsScreen(onOpen: onOpen, asTab: true);
