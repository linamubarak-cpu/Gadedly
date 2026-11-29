import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/cards.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'search_screen.dart';

/// Mockup 3 — Fabric Stores list.
class StoresScreen extends StatefulWidget {
  const StoresScreen({super.key});
  @override
  State<StoresScreen> createState() => _StoresScreenState();
}

class _StoresScreenState extends State<StoresScreen> {
  String _filter = 'All';
  bool _searching = false;
  final _q = TextEditingController();
  @override
  void dispose() { _q.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final following = context.watch<SessionProvider>().following;
    var list = cat.stores.where((s) => _q.text.isEmpty || '${s.name} ${s.subtitle} ${s.area}'.toLowerCase().contains(_q.text.toLowerCase())).toList();
    switch (_filter) {
      case 'Top Rated': list = list.where((s) => s.rating >= 4.8).toList()..sort((a, b) => b.rating.compareTo(a.rating));
      case 'Offers': list = list.where((s) => s.offer.isNotEmpty).toList();
      case 'Following': list = list.where((s) => following.contains(s.id)).toList();
      case 'Free Delivery': list = list.where((s) => s.freeDelivery).toList();
    }
    return Scaffold(
      appBar: AppBar(
        title: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _searching
              ? TextField(key: const ValueKey('q'), controller: _q, autofocus: true, onChanged: (_) => setState(() {}), style: ui(15), decoration: const InputDecoration(hintText: 'Search stores', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false))
              : const Text('Fabric Stores', key: ValueKey('t')),
        ),
        actions: [IconButton(tooltip: _searching ? 'Close search' : 'Search stores', icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded), onPressed: () => setState(() { _searching = !_searching; if (!_searching) _q.clear(); }))],
      ),
      body: Column(children: [
        PillChips(options: const ['All', 'Top Rated', 'Offers', 'Free Delivery', 'Following'], selected: _filter, onSelected: (f) => setState(() => _filter = f)),
        const SizedBox(height: 12),
        Expanded(
          child: cat.loading
              ? ListView(padding: const EdgeInsets.symmetric(horizontal: 20), children: List.generate(5, (_) => const Padding(padding: EdgeInsets.only(bottom: 12), child: Shimmer(height: 94))))
              : list.isEmpty
                  ? EmptyState(icon: Icons.storefront_outlined, title: 'No stores here', text: _filter == 'Following' ? 'Follow a store from its page to see it here.' : 'Try another filter.', action: 'Show all', onAction: () => setState(() { _filter = 'All'; _q.clear(); }))
                  : ListView.builder(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), itemCount: list.length, itemBuilder: (_, i) => StoreRow(list[i], index: i)),
        ),
      ]),
    );
  }
}

/// Mockup 4 — Fabric store catalogue.
class StoreScreen extends StatefulWidget {
  final String storeId;
  const StoreScreen({super.key, required this.storeId});
  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  @override
  void initState() {
    super.initState();
    context.read<SessionProvider>().db.addView(widget.storeId); // feeds the store's "Total Views" stat
  }

  int _tab = 0;
  String _group = 'All';
  final _q = TextEditingController();
  @override
  void dispose() { _q.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final session = context.watch<SessionProvider>();
    final s = cat.store(widget.storeId);
    if (s == null) return Scaffold(appBar: simpleBar(context, ''), body: const EmptyState(icon: Icons.storefront_outlined, title: 'Store not found', text: 'This store is no longer listed.'));
    final all = cat.byStore(s.id);
    final items = all.where((p) => p.inGroup(_group) && (_q.text.isEmpty || '${p.name} ${p.type} ${p.palette}'.toLowerCase().contains(_q.text.toLowerCase()))).toList();
    final following = session.isFollowing(s.id);

    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true, expandedHeight: 170, backgroundColor: AppColors.bg,
          leading: Padding(padding: const EdgeInsets.all(6), child: CircleAvatar(backgroundColor: fade(Colors.white, .92), child: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: AppColors.ink, size: 20), tooltip: 'Back', onPressed: () => Navigator.pop(context)))),
          title: Text(s.name),
          actions: [Padding(padding: const EdgeInsets.all(6), child: CircleAvatar(backgroundColor: fade(Colors.white, .92), child: IconButton(icon: const Icon(Icons.search_rounded, color: AppColors.ink, size: 20), tooltip: 'Search all products', onPressed: () => Navigator.push(context, fadeRoute(const SearchScreen())))))],
          flexibleSpace: FlexibleSpaceBar(background: Row(children: [for (final p in all.where((p) => p.isFabric).take(6)) Expanded(child: AppImage(p.image))])),
        ),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(children: [
            Hero(tag: 'store-${s.id}', child: Container(
              width: 60, height: 60, decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
              clipBehavior: Clip.antiAlias, child: AppImage(s.logo),
            )),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, style: ui(17, weight: FontWeight.w800)),
              const SizedBox(height: 3),
              Row(children: [RatingLine(s.rating, count: s.reviews), Text(' reviews', style: ui(12, color: AppColors.muted))]),
              const SizedBox(height: 3),
              if (s.freeDelivery) const DeliveryTag('Free delivery') else Text(s.area, style: ui(12, color: AppColors.muted)),
            ])),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: following
                  ? OutlinedButton(key: const ValueKey('f1'), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 14)), onPressed: () => session.toggleFollow(s.id), child: const Text('Following'))
                  : FilledButton(key: const ValueKey('f0'), style: FilledButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 18)), onPressed: () => session.toggleFollow(s.id), child: const Text('Follow')),
            ),
          ]),
        )),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(children: [for (final (i, t) in const ['Fabrics', 'About', 'Reviews'].indexed) Expanded(child: InkWell(
            onTap: () => setState(() => _tab = i),
            child: Column(children: [
              Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(t, style: ui(13.5, weight: FontWeight.w700, color: _tab == i ? AppColors.forest : AppColors.muted))),
              AnimatedContainer(duration: const Duration(milliseconds: 250), height: 2.5, color: _tab == i ? AppColors.forest : AppColors.border),
            ]),
          ))]),
        )),
        ..._tabBody(s, items, cat, session),
        const SliverToBoxAdapter(child: SizedBox(height: 30)),
      ]),
    );
  }

  List<Widget> _tabBody(Shop s, List<Product> items, CatalogProvider cat, SessionProvider session) {
    if (_tab == 1) {
      final team = cat.people.where((p) => p.storeId == s.id).toList();
      return [SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.tagline, style: ui(15, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(s.about, style: ui(13.5, color: AppColors.ink2, height: 1.55)),
          const SizedBox(height: 16),
          Panel(child: Column(children: [
            _info(Icons.location_on_outlined, s.address), _info(Icons.phone_outlined, s.phone), _info(Icons.schedule_rounded, s.hours), _info(Icons.workspace_premium_outlined, 'Since ${s.since}'),
          ])),
          if (team.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text('Our team', style: ui(15, weight: FontWeight.w800)),
            const SizedBox(height: 10),
            for (final p in team) Panel(margin: const EdgeInsets.only(bottom: 10), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(borderRadius: BorderRadius.circular(12), child: AppImage(p.photo, width: 64, height: 64)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: ui(14.5, weight: FontWeight.w800)),
                Text(p.role, style: ui(12, color: AppColors.muted)),
                const SizedBox(height: 4),
                RatingLine(p.rating, count: p.jobs),
                const SizedBox(height: 6),
                Text('“${p.quote}”', style: ui(12.5, color: AppColors.ink2).copyWith(fontStyle: FontStyle.italic)),
              ])),
            ])),
          ],
        ]),
      ))];
    }
    if (_tab == 2) {
      return [SliverToBoxAdapter(child: StreamBuilder<List<Review>>(
        stream: session.db.storeReviews(s.id),
        builder: (_, snap) {
          final reviews = snap.data ?? const <Review>[];
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Panel(child: Row(children: [
                Text(s.rating.toStringAsFixed(1), style: display(36)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: List.generate(5, (i) => Icon(i < s.rating.round() ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.gold, size: 18))),
                  Text('${s.reviews + reviews.length} ratings', style: ui(12, color: AppColors.muted)),
                ])),
              ])),
              const SizedBox(height: 12),
              if (!snap.hasData) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
              else if (reviews.isEmpty) Text('No Gadedly reviews yet. Reviews appear here after customers receive their orders.', style: ui(13, color: AppColors.muted))
              else for (final r in reviews) Panel(margin: const EdgeInsets.only(bottom: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: Text(r.name, style: ui(13.5, weight: FontWeight.w800))), RatingLine(r.rating.toDouble())]),
                const SizedBox(height: 4),
                Text(r.text, style: ui(13, color: AppColors.ink2)),
                const SizedBox(height: 4),
                Text('Verified order · ${shortDate(r.createdAt, time: false)}', style: ui(11, color: AppColors.muted)),
              ])),
            ]),
          );
        },
      ))];
    }
    return [
      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: SearchBox(hint: 'Search fabrics...', controller: _q, onChanged: (_) => setState(() {})),
      )),
      SliverToBoxAdapter(child: PillChips(options: const ['All', 'Upholstery', 'Curtains', 'Cushions', 'Furniture'], selected: _group, onSelected: (g) => setState(() => _group = g))),
      SliverToBoxAdapter(child: SectionTitle(_group == 'All' ? 'Featured Fabrics' : _group)),
      if (items.isEmpty)
        const SliverToBoxAdapter(child: EmptyState(icon: Icons.inventory_2_outlined, title: 'Nothing here yet', text: 'Try another category or search term.'))
      else
        productGrid(items),
    ];
  }

  Widget _info(IconData i, String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [
        Icon(i, size: 19, color: AppColors.forest), const SizedBox(width: 12), Expanded(child: Text(t, style: ui(13.5, weight: FontWeight.w600))),
      ]));
}
