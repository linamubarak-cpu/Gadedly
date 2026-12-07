import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/firebase_services.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'stores_screen.dart';

/// Mockup 7 — Recommended craftsmen.
class CraftsmenScreen extends StatefulWidget {
  const CraftsmenScreen({super.key});
  @override
  State<CraftsmenScreen> createState() => _CraftsmenScreenState();
}

class _CraftsmenScreenState extends State<CraftsmenScreen> {
  String _sort = 'Recommended';

  int _days(Person p) => int.tryParse(RegExp(r'\d+').firstMatch(p.duration)?.group(0) ?? '') ?? 3;

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final list = [...cat.people];
    switch (_sort) {
      case 'Price': list.sort((a, b) => a.priceFrom.compareTo(b.priceFrom));
      case 'Rating': list.sort((a, b) => b.rating.compareTo(a.rating));
      case 'Time': list.sort((a, b) => _days(a).compareTo(_days(b)));
      default: list.sort((a, b) => (b.rating * b.jobs).compareTo(a.rating * a.jobs));
    }
    return Scaffold(
      appBar: simpleBar(context, 'Recommended Craftsmen'),
      body: Column(children: [
        PillChips(options: const ['Recommended', 'Price', 'Rating', 'Time'], selected: _sort, onSelected: (s) => setState(() => _sort = s)),
        const SizedBox(height: 12),
        Expanded(child: list.isEmpty
            ? const EmptyState(icon: Icons.handyman_outlined, title: 'No craftsmen yet', text: 'Craftsmen appear here once the catalogue has loaded.')
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), itemCount: list.length,
                itemBuilder: (_, i) {
                  final p = list[i];
                  final store = cat.store(p.storeId);
                  return FadeSlideIn(index: i, child: Panel(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Column(children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        ClipRRect(borderRadius: BorderRadius.circular(12), child: AppImage(p.photo, width: 72, height: 72)),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.name, style: ui(15, weight: FontWeight.w800)),
                          Text(p.role, style: ui(12, color: AppColors.muted)),
                          const SizedBox(height: 4),
                          RatingLine(p.rating, count: p.jobs),
                          const SizedBox(height: 4),
                          Text('${egp(p.priceFrom)} – ${p.priceTo}', style: ui(13, weight: FontWeight.w800, color: AppColors.forest)),
                          Row(children: [const Icon(Icons.schedule_rounded, size: 14, color: AppColors.muted), const SizedBox(width: 4), Text('${p.duration} days', style: ui(12, color: AppColors.muted))]),
                        ])),
                      ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: TextButton(onPressed: () => _profile(context, p, store), child: const Text('View Profile'))),
                        const SizedBox(width: 10),
                        Expanded(child: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 40)), onPressed: () => showBookingSheet(context, kind: 'craftsman', id: p.id, name: p.name, price: p.priceFrom, subtitle: '${p.role} · ${store?.name ?? ''}'), child: const Text('Select'))),
                      ]),
                    ]),
                  ));
                },
              )),
      ]),
    );
  }

  void _profile(BuildContext context, Person p, Shop? store) => showModalBottomSheet(
        context: context, backgroundColor: AppColors.bg, isScrollControlled: true, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (ctx) => SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(16), child: AppImage(p.photo, width: 76, height: 76)),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: ui(18, weight: FontWeight.w800)), Text(p.role, style: ui(13, color: AppColors.muted)), const SizedBox(height: 4), RatingLine(p.rating, count: p.jobs),
              ])),
            ]),
            const SizedBox(height: 14),
            Text('“${p.quote}”', style: ui(14, color: AppColors.ink2).copyWith(fontStyle: FontStyle.italic)),
            const SizedBox(height: 14),
            Row(children: [_stat('${p.years}', 'Years'), _stat('${p.jobs}', 'Jobs done'), _stat(p.duration, 'Days / job')]),
            const SizedBox(height: 14),
            Wrap(spacing: 6, runSpacing: 6, children: p.skills.map((k) => Chip2(k)).toList()),
            const SizedBox(height: 16),
            if (store != null) OutlinedButton.icon(onPressed: () { Navigator.pop(ctx); Navigator.push(context, fadeRoute(StoreScreen(storeId: store.id))); }, icon: const Icon(Icons.storefront_outlined, size: 18), label: Text('Works at ${store.name}')),
          ]),
        )),
      );

  Widget _stat(String v, String l) => Expanded(child: Container(
        margin: const EdgeInsets.only(right: 8), padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
        child: Column(children: [Text(v, style: ui(16, weight: FontWeight.w800)), Text(l, style: ui(11, color: AppColors.muted))]),
      ));
}

/// Shared booking sheet for craftsmen and interior designers — saves to users/{uid}/bookings.
Future<void> showBookingSheet(BuildContext context, {required String kind, required String id, required String name, required int price, required String subtitle}) {
  final days = List.generate(7, (i) => DateTime.now().add(Duration(days: i + 1)));
  const slots = ['10:00 AM', '12:00 PM', '2:00 PM', '4:00 PM', '6:00 PM'];
  const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  var day = days.first;
  String? slot;
  final note = TextEditingController();
  var busy = false;
  return showModalBottomSheet(
    context: context, isScrollControlled: true, backgroundColor: AppColors.bg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) => Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 18),
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(kind == 'designer' ? 'Book a consultation' : 'Book $name', style: ui(18, weight: FontWeight.w800)),
        Text(subtitle, style: ui(13, color: AppColors.muted)),
        const SizedBox(height: 16),
        Text('Choose a day', style: ui(13.5, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        SizedBox(height: 64, child: ListView.separated(
          scrollDirection: Axis.horizontal, itemCount: days.length, separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final d = days[i], on = d.day == day.day;
            return GestureDetector(onTap: () => set(() => day = d), child: AnimatedContainer(
              duration: const Duration(milliseconds: 200), width: 54,
              decoration: BoxDecoration(color: on ? AppColors.forest : Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? AppColors.forest : AppColors.border)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(wd[d.weekday - 1], style: ui(11, color: on ? Colors.white70 : AppColors.muted, weight: FontWeight.w700)),
                Text('${d.day}', style: ui(17, weight: FontWeight.w800, color: on ? Colors.white : AppColors.ink)),
              ]),
            ));
          },
        )),
        const SizedBox(height: 14),
        Text('Choose a time', style: ui(13.5, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: slots.map((s) => ChoiceChip(
          label: Text(s), selected: slot == s, showCheckmark: false, onSelected: (_) => set(() => slot = s),
          selectedColor: AppColors.forest, backgroundColor: Colors.white, labelStyle: ui(12.5, weight: FontWeight.w700, color: slot == s ? Colors.white : AppColors.ink2),
        )).toList()),
        const SizedBox(height: 14),
        TextField(controller: note, maxLines: 2, decoration: InputDecoration(hintText: kind == 'designer' ? 'Room, style and what you need help with…' : 'What needs fixing? e.g. “3-seater sofa, torn fabric, sagging seat”')),
        const SizedBox(height: 14),
        KeyValue(kind == 'designer' ? 'Consultation fee' : 'Visit & estimate from', egp(price), bold: true),
        const SizedBox(height: 4),
        Text('Pay after the visit — nothing is charged now.', style: ui(12, color: AppColors.muted)),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: busy ? null : () async {
            if (slot == null) { showSnack(ctx, 'Please choose a time.', error: true); return; }
            set(() => busy = true);
            final s = context.read<SessionProvider>();
            try {
              await s.db.book(uid: s.uid, customerName: s.displayName, kind: kind, providerId: id, providerName: name, date: '${wd[day.weekday - 1]} ${day.day}/${day.month}', slot: slot!, note: note.text.trim(), price: price);
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) showSnack(context, 'Booking requested — see it under Profile › My Bookings');
            } catch (e) {
              set(() => busy = false);
              if (ctx.mounted) showSnack(ctx, AuthService.message(e), error: true);
            }
          },
          child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white)) : const Text('Confirm booking'),
        )),
      ])),
    )),
  );
}
