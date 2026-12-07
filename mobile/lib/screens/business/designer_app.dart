import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/firebase_services.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/ui.dart';
import '../designers_screen.dart';
import '../profile_screen.dart' show BookingRow;
import 'biz_common.dart';

void _open(BuildContext c, String id) => Navigator.push(c, fadeRoute(ProviderBookingScreen(bookingId: id)));

/// Mockup 14 — Interior designer business app.
class DesignerShell extends StatelessWidget {
  const DesignerShell({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.read<SessionProvider>();
    return ChangeNotifierProvider(
      create: (_) => BizData(s.db, Roles.designer, s.linkedId),
      child: BizShell(alertsTab: 3, tabs: [
        (Icons.home_outlined, Icons.home_rounded, 'Home', const _DesignerHome()),
        (Icons.design_services_outlined, Icons.design_services_rounded, 'Consultations', const _ConsultationsTab()),
        (Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'Calendar', BookingsCalendarScreen(asTab: true, onOpen: (c, b) => _open(c, b.id))),
        (Icons.notifications_none_rounded, Icons.notifications_rounded, 'Alerts', bizNotifications(onOpen: (c, n) { if (n.ref.isNotEmpty) _open(c, n.ref); })),
        (Icons.person_outline_rounded, Icons.person_rounded, 'Profile', const _DesignerProfile()),
      ]),
    );
  }
}

Designer? _me(BuildContext context) {
  final id = context.read<SessionProvider>().linkedId;
  return context.watch<CatalogProvider>().designer(id);
}

class _DesignerHome extends StatelessWidget {
  const _DesignerHome();
  @override
  Widget build(BuildContext context) {
    final me = _me(context);
    final data = context.watch<BizData>();
    final shell = BizShell.of(context);
    final earnings = data.completed.fold(0, (s, b) => s + b.price);
    final upcoming = data.bookings.where((b) => b.open).toList();
    final unreadMsgs = data.bookings.where((b) => b.messages.isNotEmpty && b.messages.last.from == 'customer').length;
    return Scaffold(
      body: SafeArea(child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        BizHeader(
          avatar: Monogram(me?.name ?? 'Designer', hex: me?.color ?? '#2C6B56', size: 50),
          title: me?.name ?? 'Interior Designer', subtitle: me?.title ?? 'Interior Designer',
          extra: me == null ? null : RatingLine(me.rating, count: me.reviews, size: 11.5), alertsTab: 3,
        ),
        if (data.error != null) Padding(padding: const EdgeInsets.all(20), child: Text(data.error!, style: ui(13, color: AppColors.error))),
        Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 0), child: Row(children: [
          Expanded(child: KpiCard(label: 'Total Consultations', value: '${(me?.reviews ?? 0) + data.completed.length}', icon: Icons.groups_2_outlined, delta: '${data.requested.length} new requests')),
          const SizedBox(width: 10),
          Expanded(child: KpiCard(label: 'Earnings', value: egp(earnings), icon: Icons.account_balance_wallet_outlined, dark: true, delta: '${data.completed.length} completed here')),
        ])),
        Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 0), child: Row(children: [
          QuickAction(Icons.photo_library_outlined, 'Portfolio', () => Navigator.push(context, fadeRoute(const _PortfolioScreen()))),
          QuickAction(Icons.calendar_month_outlined, 'Calendar', () => shell?.go(2)),
          QuickAction(Icons.chat_bubble_outline_rounded, 'Messages', badge: unreadMsgs, () => Navigator.push(context, fadeRoute(ChangeNotifierProvider.value(value: data,
              child: MessagesScreen(openOrder: (c, o) {}, openBooking: (c, b) => _open(c, b.id)))))),
          QuickAction(Icons.payments_outlined, 'Earnings', () => Navigator.push(context, fadeRoute(ChangeNotifierProvider.value(value: data, child: const EarningsScreen(includeOrders: false))))),
        ])),
        SectionTitle('Upcoming Consultations', action: 'View All', onAction: () => shell?.go(1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: data.loading
              ? const Shimmer(height: 80)
              : upcoming.isEmpty
                  ? Panel(child: Text('No consultations yet. Customers book you from the “Interior Designers” screen — try it with the customer demo account.', style: ui(13, color: AppColors.muted)))
                  : Column(children: [for (final b in upcoming.take(6)) BookingRow(b, showCustomer: true, onTap: () => _open(context, b.id))]),
        ),
      ])),
    );
  }
}

class _ConsultationsTab extends StatefulWidget {
  const _ConsultationsTab();
  @override
  State<_ConsultationsTab> createState() => _ConsultationsTabState();
}

class _ConsultationsTabState extends State<_ConsultationsTab> {
  String _filter = 'Requested';
  @override
  Widget build(BuildContext context) {
    final data = context.watch<BizData>();
    final list = switch (_filter) {
      'Requested' => data.requested,
      'Upcoming' => data.accepted,
      'Completed' => data.completed,
      _ => data.bookings,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Consultations')),
      body: Column(children: [
        PillChips(options: const ['Requested', 'Upcoming', 'Completed', 'All'], selected: _filter, onSelected: (f) => setState(() => _filter = f)),
        const SizedBox(height: 12),
        Expanded(child: data.loading
            ? const Center(child: CircularProgressIndicator())
            : list.isEmpty
                ? const EmptyState(icon: Icons.design_services_outlined, title: 'Nothing here', text: 'Accept requests to move them to Upcoming, then mark them completed after the session.')
                : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [for (final (i, b) in list.indexed) FadeSlideIn(index: i, child: BookingRow(b, showCustomer: true, onTap: () => _open(context, b.id)))])),
      ]),
    );
  }
}

class _PortfolioScreen extends StatefulWidget {
  const _PortfolioScreen();
  @override
  State<_PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends State<_PortfolioScreen> {
  final _bio = TextEditingController(), _styles = TextEditingController(), _price = TextEditingController();
  bool _filled = false, _saving = false;
  @override
  void dispose() { for (final c in [_bio, _styles, _price]) { c.dispose(); } super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final me = _me(context);
    if (me != null && !_filled) { _filled = true; _bio.text = me.bio; _styles.text = me.styles.join(', '); _price.text = '${me.price}'; }
    return Scaffold(
      appBar: simpleBar(context, 'Portfolio'),
      body: me == null ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        Center(child: Monogram(me.name, hex: me.color, size: 84)),
        const SizedBox(height: 10),
        Center(child: Text(me.name, style: ui(17, weight: FontWeight.w800))),
        Center(child: Text('${me.title} · ${me.years} years', style: ui(12.5, color: AppColors.muted))),
        const SizedBox(height: 18),
        Text('Public profile', style: ui(14, weight: FontWeight.w800)),
        Text('Shown to customers on the “Interior Designers” screen.', style: ui(12, color: AppColors.muted)),
        const SizedBox(height: 10),
        TextField(controller: _bio, maxLines: 4, decoration: const InputDecoration(labelText: 'Bio')),
        const SizedBox(height: 10),
        TextField(controller: _styles, decoration: const InputDecoration(labelText: 'Styles (comma separated)', hintText: 'Modern, Minimal')),
        const SizedBox(height: 10),
        TextField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price per session (EGP)')),
        const SizedBox(height: 16),
        FilledButton(onPressed: _saving ? null : () async {
          final price = int.tryParse(_price.text.trim());
          if (price == null || price <= 0) { showSnack(context, 'Enter a valid session price.', error: true); return; }
          setState(() => _saving = true);
          try {
            await context.read<SessionProvider>().db.updateDesigner(me.id, {'bio': _bio.text.trim(), 'styles': _styles.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(), 'price': price});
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

class _DesignerProfile extends StatelessWidget {
  const _DesignerProfile();
  @override
  Widget build(BuildContext context) {
    final me = _me(context);
    final data = context.watch<BizData>();
    return BizProfileScreen(
      avatar: Monogram(me?.name ?? 'Designer', hex: me?.color ?? '#2C6B56', size: 58),
      title: me?.name ?? 'Interior Designer', roleLabel: 'Interior designer',
      extra: [
        (Icons.photo_library_outlined, 'Portfolio & pricing', () => Navigator.push(context, fadeRoute(const _PortfolioScreen()))),
        (Icons.payments_outlined, 'Earnings', () => Navigator.push(context, fadeRoute(ChangeNotifierProvider.value(value: data, child: const EarningsScreen(includeOrders: false))))),
        (Icons.visibility_outlined, 'See how customers find you', () => Navigator.push(context, fadeRoute(const DesignersScreen()))),
      ],
    );
  }
}

