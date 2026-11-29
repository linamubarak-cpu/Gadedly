import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/firebase_services.dart';
import '../theme/app_theme.dart';
import '../widgets/cards.dart';
import '../widgets/common.dart';
import '../widgets/order_widgets.dart';
import '../widgets/ui.dart';
import 'notifications_screen.dart';
import 'orders_screen.dart';
import 'search_screen.dart';

/// Profile avatar: a chosen fabric swatch or initials.
class UserAvatar extends StatelessWidget {
  final double size;
  const UserAvatar({super.key, this.size = 56});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    final photo = s.profile?.photoUrl ?? '';
    final initials = s.displayName.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).map((w) => w[0]).take(2).join().toUpperCase();
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.cognac100, border: Border.all(color: Colors.white, width: 2), boxShadow: AppShadows.soft),
      clipBehavior: Clip.antiAlias,
      child: photo.isNotEmpty ? AppImage(photo) : Center(child: Text(initials.isEmpty ? '?' : initials, style: ui(size * .34, weight: FontWeight.w800, color: AppColors.cognac600))),
    );
  }
}

/// Mockup 11 — Profile.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    void open(Widget w) => Navigator.push(context, fadeRoute(w));
    final rows = <(IconData, String, String?, VoidCallback)>[
      (Icons.receipt_long_outlined, 'My Orders', null, () => open(const OrdersScreen(pushed: true))),
      (Icons.event_note_outlined, 'My Bookings', null, () => open(const BookingsScreen())),
      (Icons.favorite_border_rounded, 'Saved Items', '${s.favorites.length}', () => open(const SavedScreen())),
      (Icons.star_outline_rounded, 'My Reviews', null, () => open(const MyReviewsScreen())),
      (Icons.location_on_outlined, 'Addresses', '${s.addresses.length}', () => open(const AddressesScreen())),
      (Icons.credit_card_outlined, 'Payment Methods', null, () => open(const PaymentMethodsScreen())),
      (Icons.notifications_none_rounded, 'Notifications', s.unread > 0 ? '${s.unread} new' : null, () => open(const NotificationsScreen())),
      (Icons.help_outline_rounded, 'Help & Support', null, () => open(const HelpScreen())),
      (Icons.settings_outlined, 'Settings', null, () => open(const SettingsScreen())),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        FadeSlideIn(child: Panel(
          onTap: () => open(const SettingsScreen()),
          child: Row(children: [
            const UserAvatar(size: 58),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.displayName, style: ui(17, weight: FontWeight.w800)),
              Text(s.user?.email ?? '', style: ui(12.5, color: AppColors.muted)),
            ])),
            const Icon(Icons.edit_outlined, size: 19, color: AppColors.muted),
          ]),
        )),
        const SizedBox(height: 14),
        Panel(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [
          for (final (i, r) in rows.indexed) ...[
            ListTile(
              onTap: r.$4, dense: true, visualDensity: const VisualDensity(vertical: -1),
              leading: Icon(r.$1, color: AppColors.ink2, size: 21),
              title: Text(r.$2, style: ui(14, weight: FontWeight.w700)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (r.$3 != null && r.$3 != '0') Text(r.$3!, style: ui(12, color: AppColors.muted, weight: FontWeight.w700)),
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ]),
            ),
            if (i < rows.length - 1) const Divider(height: 1, indent: 56),
          ],
        ])),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.errorBg, width: 1.5)),
          onPressed: () async {
            final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: const Text('Log out?'), actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Stay')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Log out', style: TextStyle(color: AppColors.error))),
            ]));
            if (ok == true) await s.auth.logout();
          },
          icon: const Icon(Icons.logout_rounded), label: const Text('Log out'),
        ),
      ]),
    );
  }
}

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final favs = context.watch<SessionProvider>().favorites;
    final cat = context.watch<CatalogProvider>();
    final items = favs.map(cat.product).whereType<Product>().toList();
    return Scaffold(
      appBar: simpleBar(context, 'Saved Items'),
      body: items.isEmpty
          ? EmptyState(icon: Icons.favorite_border_rounded, title: 'Nothing saved yet', text: 'Tap the heart on any fabric or furniture piece to keep it here.', action: 'Browse fabrics', onAction: () => Navigator.pushReplacement(context, fadeRoute(const SearchScreen())))
          : CustomScrollView(slivers: [const SliverToBoxAdapter(child: SizedBox(height: 8)), productGrid(items)]),
    );
  }
}

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});
  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  Stream<List<Booking>>? _stream;
  @override
  Widget build(BuildContext context) {
    final s = context.read<SessionProvider>();
    _stream ??= s.db.bookingsForCustomer(s.uid);
    return Scaffold(
      appBar: simpleBar(context, 'My Bookings'),
      body: StreamBuilder<List<Booking>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return EmptyState(icon: Icons.cloud_off_rounded, title: 'Couldn’t load bookings', text: AuthService.message(snap.error!));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) return const EmptyState(icon: Icons.event_note_outlined, title: 'No bookings yet', text: 'Book a craftsman or an interior designer from the Home screen.');
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), itemCount: list.length,
            itemBuilder: (_, i) => FadeSlideIn(index: i, child: BookingRow(list[i], showCustomer: false, onTap: () => Navigator.push(context, fadeRoute(BookingDetailScreen(bookingId: list[i].id))))),
          );
        },
      ),
    );
  }
}

/// Booking list row shared by customer and provider screens.
class BookingRow extends StatelessWidget {
  final Booking b;
  final bool showCustomer;
  final VoidCallback onTap;
  const BookingRow(this.b, {super.key, required this.showCustomer, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final designer = b.kind == 'designer';
    return Panel(
      margin: const EdgeInsets.only(bottom: 10), onTap: onTap,
      child: Row(children: [
        IconTile(designer ? Icons.design_services_outlined : Icons.handyman_outlined, bg: designer ? AppColors.tintBlue : AppColors.tintRose, fg: designer ? const Color(0xFF3F6E78) : const Color(0xFFC0614A)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(showCustomer ? b.customerName : b.providerName, style: ui(14, weight: FontWeight.w800)),
          Text('${designer ? 'Design consultation' : 'Craftsman visit'} · ${b.date}, ${b.slot}', style: ui(12, color: AppColors.muted)),
          if (b.note.isNotEmpty) Text(b.note, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(12, color: AppColors.ink2)),
        ])),
        const SizedBox(width: 8),
        bookingChip(b.status),
      ]),
    );
  }
}

/// Customer view of one booking: status, designer recommendations, messages, cancel.
class BookingDetailScreen extends StatelessWidget {
  final String bookingId;
  const BookingDetailScreen({super.key, required this.bookingId});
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
        return Scaffold(
          appBar: simpleBar(context, b.kind == 'designer' ? 'Consultation' : 'Craftsman visit'),
          body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text(b.providerName, style: ui(16, weight: FontWeight.w800))), bookingChip(b.status)]),
              const SizedBox(height: 6),
              KeyValue('When', '${b.date}, ${b.slot}'),
              KeyValue(b.kind == 'designer' ? 'Consultation fee' : 'Visit from', egp(b.price)),
              if (b.note.isNotEmpty) KeyValue('Your note', b.note),
            ])),
            if (b.response.isNotEmpty || recs.isNotEmpty) ...[
              const SizedBox(height: 12),
              Panel(color: AppColors.tintBlue, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Recommendations', style: ui(14, weight: FontWeight.w800)),
                if (b.response.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(b.response, style: ui(13, color: AppColors.ink2, height: 1.5))),
                if (recs.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(height: 210, child: ListView.separated(
                    scrollDirection: Axis.horizontal, itemCount: recs.length, separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, i) => SizedBox(width: 150, child: ProductCard(recs[i], index: i)),
                  )),
                ],
              ])),
            ],
            const SizedBox(height: 12),
            ChatThread(messages: b.messages, me: 'customer', emptyText: 'Send ${b.providerName} details, measurements or questions.',
                onSend: (t) => s.db.sendBookingMessage(b, ChatMessage(from: 'customer', name: s.displayName, text: t, at: DateTime.now()))),
            if (b.open) ...[
              const SizedBox(height: 14),
              OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: AppColors.error), onPressed: () async {
                try { await s.db.setBookingStatus(b, 'Cancelled', byRole: Roles.customer); if (context.mounted) showSnack(context, 'Booking cancelled'); }
                catch (e) { if (context.mounted) showSnack(context, AuthService.message(e), error: true); }
              }, child: const Text('Cancel booking')),
            ],
          ]),
        );
      },
    );
  }
}

class MyReviewsScreen extends StatelessWidget {
  const MyReviewsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.read<SessionProvider>();
    final cat = context.watch<CatalogProvider>();
    return Scaffold(
      appBar: simpleBar(context, 'My Reviews'),
      body: StreamBuilder<List<Review>>(
        stream: s.db.myReviews(s.uid),
        builder: (context, snap) {
          if (snap.hasError) return EmptyState(icon: Icons.cloud_off_rounded, title: 'Couldn’t load reviews', text: AuthService.message(snap.error!));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) return const EmptyState(icon: Icons.star_outline_rounded, title: 'No reviews yet', text: 'After an order is delivered you can rate the store from the tracking screen.');
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
            for (final r in list) Panel(margin: const EdgeInsets.only(bottom: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text(cat.store(r.storeId)?.name ?? 'Store', style: ui(14, weight: FontWeight.w800))), RatingLine(r.rating.toDouble())]),
              const SizedBox(height: 4),
              Text(r.text, style: ui(13, color: AppColors.ink2)),
              Text(shortDate(r.createdAt, time: false), style: ui(11, color: AppColors.muted)),
            ])),
          ]);
        },
      ),
    );
  }
}

class AddressesScreen extends StatelessWidget {
  const AddressesScreen({super.key});
  void _add(BuildContext context, SessionProvider s) {
    final c = TextEditingController();
    final form = GlobalKey<FormState>();
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: AppColors.bg, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 18),
        child: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('New address', style: ui(18, weight: FontWeight.w800)),
          const SizedBox(height: 12),
          TextFormField(controller: c, autofocus: true, maxLines: 2, decoration: const InputDecoration(hintText: 'Building, street, area, city'), validator: (v) => (v == null || v.trim().length < 8) ? 'Please enter the full address.' : null),
          const SizedBox(height: 12),
          FilledButton(onPressed: () async {
            if (!form.currentState!.validate()) return;
            await s.addAddress(c.text);
            if (ctx.mounted) Navigator.pop(ctx);
          }, child: const Text('Save address')),
        ])),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    return Scaffold(
      appBar: simpleBar(context, 'Addresses'),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _add(context, s), backgroundColor: AppColors.forest, foregroundColor: Colors.white, icon: const Icon(Icons.add_rounded), label: const Text('Add address')),
      body: s.addresses.isEmpty
          ? const EmptyState(icon: Icons.location_on_outlined, title: 'No saved addresses', text: 'Add an address to check out faster.')
          : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 90), children: [
              for (final a in s.addresses) Panel(margin: const EdgeInsets.only(bottom: 10), child: Row(children: [
                const IconTile(Icons.location_on_outlined, size: 36),
                const SizedBox(width: 12),
                Expanded(child: Text(a, style: ui(13.5, weight: FontWeight.w600))),
                IconButton(tooltip: 'Delete address', icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error), onPressed: () => s.removeAddress(a)),
              ])),
            ]),
    );
  }
}

class PaymentMethodsScreen extends StatelessWidget {
  const PaymentMethodsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    final current = s.profile?.defaultPayment ?? 'card';
    Widget option(String v, IconData icon, String title, String sub) => Panel(
          margin: const EdgeInsets.only(bottom: 10), color: current == v ? AppColors.forest100 : Colors.white,
          onTap: () => s.db.updateProfile(s.uid, {'defaultPayment': v}),
          child: Row(children: [
            Icon(current == v ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: current == v ? AppColors.forest : AppColors.muted),
            const SizedBox(width: 12), Icon(icon, color: AppColors.ink2), const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: ui(14, weight: FontWeight.w800)), Text(sub, style: ui(12, color: AppColors.muted))])),
          ]),
        );
    return Scaffold(
      appBar: simpleBar(context, 'Payment Methods'),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        Text('Default for checkout', style: ui(13, color: AppColors.muted, weight: FontWeight.w700)),
        const SizedBox(height: 10),
        option('card', Icons.credit_card_rounded, 'Card', 'Simulated in this demo — no real charge'),
        option('cod', Icons.payments_outlined, 'Cash on Delivery', 'Pay the store when your order arrives'),
        const SizedBox(height: 8),
        Text('For your security, card numbers are never saved.', style: ui(12, color: AppColors.muted)),
      ]),
    );
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});
  static const _faq = [
    ('How do I know how much fabric I need?', 'Open any fabric and tap “Estimate”. It suggests meters for common furniture. Your craftsman confirms the exact cut.'),
    ('Can I see the fabric before buying?', 'Yes — visit the store (address on its About tab) or ask the craftsman to bring samples during the visit.'),
    ('How does order tracking work?', 'Each order moves through confirmed → fabric picked up → work started → in progress → ready → delivered. You get a notification at every step.'),
    ('Can I cancel?', 'You can cancel from the tracking screen until the craftsman starts work. Fabric returns to the store’s stock automatically.'),
    ('Are payments real?', 'Not in this demo. Card payments are simulated and clearly labelled; cash on delivery is also available.'),
    ('What is the Renovation Assistant?', 'A free guided assistant that asks a few questions and suggests services, fabrics, a craftsman and a cost estimate. It is rule-based, not an AI chatbot.'),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: simpleBar(context, 'Help & Support'),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
          Panel(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [
            for (final q in _faq) Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(title: Text(q.$1, style: ui(13.5, weight: FontWeight.w700)), childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14), expandedAlignment: Alignment.centerLeft,
                  children: [Text(q.$2, style: ui(13, color: AppColors.ink2, height: 1.5))]),
            ),
          ])),
          const SizedBox(height: 14),
          Panel(child: Row(children: [
            const IconTile(Icons.support_agent_outlined),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Still need help?', style: ui(14, weight: FontWeight.w800)), Text('support@gadedly.com · Sat–Thu, 10am–8pm', style: ui(12, color: AppColors.muted))])),
          ])),
        ]),
      );
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: context.read<SessionProvider>().profile?.name ?? '');
  late final _phone = TextEditingController(text: context.read<SessionProvider>().profile?.phone ?? '');
  bool _saving = false;
  @override
  void dispose() { _name.dispose(); _phone.dispose(); super.dispose(); }

  Future<void> _save(SessionProvider s) async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await s.db.updateProfile(s.uid, {'name': _name.text.trim(), 'phone': _phone.text.trim()});
      await s.user?.updateDisplayName(_name.text.trim());
      if (mounted) showSnack(context, 'Profile saved');
    } catch (e) {
      if (mounted) showSnack(context, AuthService.message(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    final swatches = context.watch<CatalogProvider>().fabrics.map((f) => f.image).toList();
    final current = s.profile?.photoUrl ?? '';
    return Scaffold(
      appBar: simpleBar(context, 'Settings'),
      body: Form(key: _form, child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        Center(child: const UserAvatar(size: 84)),
        const SizedBox(height: 14),
        Text('Avatar', style: ui(13.5, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        SizedBox(height: 48, child: ListView.separated(
          scrollDirection: Axis.horizontal, itemCount: swatches.length + 1, separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final v = i == 0 ? '' : swatches[i - 1];
            final on = v == current;
            return Semantics(button: true, selected: on, label: i == 0 ? 'Use initials' : 'Fabric avatar', child: GestureDetector(
              onTap: () => s.db.updateProfile(s.uid, {'photoUrl': v}),
              child: AnimatedContainer(duration: const Duration(milliseconds: 200), width: 48, height: 48,
                decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.linen, border: Border.all(color: on ? AppColors.forest : Colors.white, width: on ? 3 : 2)),
                clipBehavior: Clip.antiAlias, child: i == 0 ? const Icon(Icons.text_fields_rounded, color: AppColors.forest, size: 20) : AppImage(v)),
            ));
          },
        )),
        const SizedBox(height: 20),
        TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline_rounded)), validator: (v) => (v == null || v.trim().length < 2) ? 'Please enter your name.' : null),
        const SizedBox(height: 12),
        TextFormField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone', prefixIcon: Icon(Icons.phone_outlined)),
            validator: (v) => (v != null && v.trim().isNotEmpty && !RegExp(r'^[+\d][\d\s-]{6,}$').hasMatch(v.trim())) ? 'Please enter a valid phone number.' : null),
        const SizedBox(height: 12),
        TextFormField(initialValue: s.user?.email ?? '', enabled: false, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded))),
        const SizedBox(height: 18),
        FilledButton(onPressed: _saving ? null : () => _save(s), child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white)) : const Text('Save changes')),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: () async {
          try { await s.auth.resetPassword(s.user!.email!); if (context.mounted) showSnack(context, 'Password reset link sent to ${s.user!.email}'); }
          catch (e) { if (context.mounted) showSnack(context, AuthService.message(e), error: true); }
        }, icon: const Icon(Icons.lock_reset_rounded), label: const Text('Reset password by email')),
      ])),
    );
  }
}
