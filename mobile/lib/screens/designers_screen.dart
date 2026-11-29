import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'craftsmen_screen.dart';

/// Mockup 8 — Interior designer booking (paid consultations).
class DesignersScreen extends StatelessWidget {
  const DesignersScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final designers = context.watch<CatalogProvider>().designers;
    return Scaffold(
      appBar: simpleBar(context, 'Interior Designers'),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        FadeSlideIn(child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: AppColors.tintBeige, borderRadius: BorderRadius.circular(AppRadius.lg)),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Get expert advice from professional interior designers', style: ui(15, weight: FontWeight.w800, height: 1.3)),
              const SizedBox(height: 6),
              Text('Help with colour choices, fabric selection and full room design.', style: ui(12.5, color: AppColors.muted)),
            ])),
            const SizedBox(width: 10),
            Icon(Icons.chair_outlined, size: 54, color: fade(AppColors.cognac600, .5)),
          ]),
        )),
        const SizedBox(height: 16),
        if (designers.isEmpty) const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator())),
        for (final (i, d) in designers.indexed) FadeSlideIn(index: i + 1, child: Panel(
          margin: const EdgeInsets.only(bottom: 12),
          child: Column(children: [
            Row(children: [
              Monogram(d.name, hex: d.color, size: 62),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.name, style: ui(15, weight: FontWeight.w800)),
                Text(d.title, style: ui(12, color: AppColors.muted)),
                const SizedBox(height: 4),
                RatingLine(d.rating, count: d.reviews),
                const SizedBox(height: 4),
                Text('${egp(d.price)}/session', style: ui(13, weight: FontWeight.w800, color: AppColors.forest)),
              ])),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextButton(onPressed: () => _profile(context, d), child: const Text('View Profile'))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 40)), onPressed: () => _book(context, d), child: const Text('Book'))),
            ]),
          ]),
        )),
      ]),
    );
  }

  void _book(BuildContext context, Designer d) => showBookingSheet(context, kind: 'designer', id: d.id, name: d.name, price: d.price, subtitle: '${d.title} · ${d.styles.join(' & ')}');

  void _profile(BuildContext context, Designer d) => showModalBottomSheet(
        context: context, backgroundColor: AppColors.bg, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (ctx) => SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Monogram(d.name, hex: d.color, size: 70),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(d.name, style: ui(18, weight: FontWeight.w800)), Text('${d.title} · ${d.years} years', style: ui(13, color: AppColors.muted)), RatingLine(d.rating, count: d.reviews)])),
            ]),
            const SizedBox(height: 14),
            Text(d.bio, style: ui(14, color: AppColors.ink2, height: 1.5)),
            const SizedBox(height: 12),
            Wrap(spacing: 6, children: d.styles.map((s) => Chip2(s)).toList()),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: () { Navigator.pop(ctx); _book(context, d); }, child: Text('Book · ${egp(d.price)}/session'))),
          ]),
        )),
      );
}
