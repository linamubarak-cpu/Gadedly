import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/cards.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';

const colorSwatches = {'Neutral': Color(0xFFD9CBB0), 'Gold': Color(0xFFC9A75A), 'Grey': Color(0xFF8A8F8C), 'Brown': Color(0xFF7A4B2A), 'Blue': Color(0xFF3D6A9E), 'Purple': Color(0xFF6B3F6B),
  'Red': Color(0xFFA3242C), 'Green': Color(0xFF2F6B45), 'Teal': Color(0xFF2E8A86), 'Pink': Color(0xFFE2A9A4), 'Orange': Color(0xFFC66B45)};

/// Search all products with category, store, colour, price and sort filters.
class SearchScreen extends StatefulWidget {
  final String? category;
  const SearchScreen({super.key, this.category});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _q = TextEditingController();
  late String _category = widget.category ?? 'All';
  String? _store, _color;
  double? _maxPrice;
  String _sort = 'featured';

  @override
  void dispose() { _q.dispose(); super.dispose(); }

  int get _activeFilters => [_store, _color, _maxPrice].where((e) => e != null).length + (_sort != 'featured' ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final results = cat.search(query: _q.text, category: _category == 'All' ? null : _category, storeId: _store, color: _color, maxPrice: _maxPrice, sort: _sort);
    return Scaffold(
      appBar: simpleBar(context, 'Search'),
      body: CustomScrollView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, slivers: [
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Row(children: [
            Expanded(child: SearchBox(
              hint: 'Velvet, emerald, Raytex…', controller: _q, onChanged: (_) => setState(() {}),
              trailing: _q.text.isEmpty ? null : IconButton(icon: const Icon(Icons.close_rounded, size: 18), tooltip: 'Clear', onPressed: () { _q.clear(); setState(() {}); }),
            )),
            const SizedBox(width: 10),
            Badge(
              isLabelVisible: _activeFilters > 0, label: Text('$_activeFilters'), backgroundColor: AppColors.cognac,
              child: Material(color: AppColors.forest, borderRadius: BorderRadius.circular(12), child: InkWell(
                borderRadius: BorderRadius.circular(12), onTap: () => _openFilters(cat),
                child: const SizedBox(width: 48, height: 48, child: Icon(Icons.tune_rounded, color: Colors.white, semanticLabel: 'Filters')),
              )),
            ),
          ]),
        )),
        SliverToBoxAdapter(child: PillChips(options: ['All', ...cat.categories], selected: _category, onSelected: (c) => setState(() => _category = c))),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Text('${results.length} result${results.length == 1 ? '' : 's'}', style: ui(13, color: AppColors.muted, weight: FontWeight.w600)),
        )),
        if (cat.loading)
          const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
        else if (results.isEmpty)
          SliverFillRemaining(hasScrollBody: false, child: EmptyState(icon: Icons.search_off_rounded, title: 'No matches', text: 'Try another colour, weave or store — or clear your filters.', action: 'Clear filters',
              onAction: () => setState(() { _q.clear(); _category = 'All'; _store = _color = null; _maxPrice = null; _sort = 'featured'; })))
        else
          productGrid(results, padding: const EdgeInsets.fromLTRB(20, 0, 20, 30)),
      ]),
    );
  }

  void _openFilters(CatalogProvider cat) {
    final maxAll = cat.products.isEmpty ? 10000.0 : cat.products.map((p) => p.price).reduce((a, b) => a > b ? a : b).ceilToDouble();
    String? store = _store, color = _color;
    double price = _maxPrice ?? maxAll;
    String sort = _sort;
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: AppColors.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        Widget label(String t) => Padding(padding: const EdgeInsets.only(bottom: 8, top: 16), child: Text(t, style: ui(13, weight: FontWeight.w800)));
        Widget chips(List<(String?, String)> opts, String? value, void Function(String?) pick) => Wrap(spacing: 8, runSpacing: 8, children: opts.map((o) {
              final on = value == o.$1;
              return ChoiceChip(label: Text(o.$2), selected: on, showCheckmark: false, onSelected: (_) => set(() => pick(o.$1)),
                  selectedColor: AppColors.forest, backgroundColor: Colors.white, labelStyle: ui(12.5, weight: FontWeight.w700, color: on ? Colors.white : AppColors.ink2));
            }).toList());
        return SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 14),
            Text('Filters', style: ui(19, weight: FontWeight.w800)),
            label('Sort by'),
            chips([('featured', 'Featured'), ('price-asc', 'Price ↑'), ('price-desc', 'Price ↓'), ('rating', 'Top rated'), ('name', 'A–Z')], sort, (v) => sort = v ?? 'featured'),
            label('Store'),
            chips([(null, 'All stores'), ...cat.stores.map((s) => (s.id, s.name.split(' ').first))], store, (v) => store = v),
            label('Colour'),
            Wrap(spacing: 10, runSpacing: 10, children: colorSwatches.entries.map((e) => Semantics(
              button: true, selected: color == e.key, label: e.key,
              child: GestureDetector(
                onTap: () => set(() => color = color == e.key ? null : e.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200), width: 34, height: 34,
                  decoration: BoxDecoration(color: e.value, shape: BoxShape.circle, border: Border.all(color: color == e.key ? AppColors.forest : Colors.white, width: color == e.key ? 3 : 2), boxShadow: AppShadows.soft),
                  child: color == e.key ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
                ),
              ),
            )).toList()),
            label('Max price · EGP ${price.round()}'),
            Slider(value: price.clamp(100.0, maxAll), min: 100, max: maxAll, divisions: 60, activeColor: AppColors.forest, onChanged: (v) => set(() => price = v)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => set(() { store = null; color = null; price = maxAll; sort = 'featured'; }), child: const Text('Reset'))),
              const SizedBox(width: 12),
              Expanded(child: FilledButton(onPressed: () {
                setState(() { _store = store; _color = color; _maxPrice = price >= maxAll ? null : price; _sort = sort; });
                Navigator.pop(ctx);
              }, child: const Text('Show results'))),
            ]),
          ])),
        ));
      }),
    );
  }
}
