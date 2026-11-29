import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'cart_screen.dart';
import 'stores_screen.dart';

/// Mockup 5 — Fabric details.
class ProductScreen extends StatefulWidget {
  final String productId;
  const ProductScreen({super.key, required this.productId});
  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  final _pages = PageController();
  int _page = 0;
  double? _qty;
  bool _adding = false;

  static const _estimates = [('Dining chair', 1.5), ('Armchair', 5.0), ('Wingback chair', 6.0), ('Two-seater sofa', 8.0), ('Three-seater sofa', 11.0), ('Corner sofa', 16.0), ('Headboard', 3.5), ('Cushion', .5)];

  @override
  void dispose() { _pages.dispose(); super.dispose(); }

  Future<void> _add(Product p) async {
    setState(() => _adding = true);
    try {
      await context.read<SessionProvider>().addToCart(p, _qty ?? 1);
      if (mounted) showSnack(context, '${p.name} added to cart', action: 'View cart', onAction: () => Navigator.push(context, fadeRoute(const CartScreen())));
    } catch (_) {
      if (mounted) showSnack(context, 'Could not add to cart. Check your connection.', error: true);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  void _estimate(Product p) => showModalBottomSheet(
        context: context, backgroundColor: AppColors.bg, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (ctx) => SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('How much fabric do I need?', style: ui(18, weight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Typical amounts for ${p.width} cm wide fabric. Your craftsman confirms the exact cut.', style: ui(13, color: AppColors.muted)),
            const SizedBox(height: 8),
            ..._estimates.map((e) => ListTile(
                  contentPadding: EdgeInsets.zero, dense: true, title: Text(e.$1, style: ui(14, weight: FontWeight.w700)),
                  subtitle: Text('${e.$2} m · ${egp(e.$2 * p.price)}', style: ui(12.5, color: AppColors.muted)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () { setState(() => _qty = e.$2); Navigator.pop(ctx); },
                )),
          ]),
        )),
      );

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final p = cat.product(widget.productId);
    if (p == null) return Scaffold(appBar: simpleBar(context, ''), body: const EmptyState(icon: Icons.search_off_rounded, title: 'Product not found', text: 'This item may have been removed.'));
    final store = cat.store(p.storeId);
    final qty = _qty ?? 1;
    final siblings = cat.byStore(p.storeId).where((x) => x.isFabric).toList();
    final stage = (Widget c) => Container(color: AppColors.linen, padding: const EdgeInsets.fromLTRB(28, 70, 28, 30), alignment: Alignment.center, child: c);
    final views = p.isFabric
        ? <Widget>[AppImage(p.image), Transform.scale(scale: 2.2, child: AppImage(p.image)), stage(FurniturePreview(shape: 'sofa', fabricImage: p.image)), stage(FurniturePreview(shape: 'armchair', fabricImage: p.image))]
        : <Widget>[stage(FurniturePreview(shape: p.shape, fabricImage: p.image)), AppImage(p.image)];
    final specs = p.isFabric
        ? [('Material', p.composition), ('Width', '${(p.width / 100).toStringAsFixed(1)} meters'), ('Weight', p.weight > 0 ? '${p.weight} gsm' : '—'), ('Durability', p.rubs > 0 ? '${p.rubs} rubs' : '—'), ('Pattern', p.category), ('Brand', store?.name ?? ''), ('In stock', '${p.stock % 1 == 0 ? p.stock.toInt() : p.stock} m')]
        : [('Fabric used', '${p.meters} m'), ('Labour', egp(p.labor)), ('Ready in', '~${p.days} days'), ('Made by', store?.name ?? ''), ('Includes', 'Pickup & delivery')];

    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          expandedHeight: 300, pinned: true, backgroundColor: AppColors.bg,
          leading: Padding(padding: const EdgeInsets.all(6), child: CircleAvatar(backgroundColor: fade(Colors.white, .92), child: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: AppColors.ink, size: 20), tooltip: 'Back', onPressed: () => Navigator.pop(context)))),
          actions: [Padding(padding: const EdgeInsets.only(right: 10), child: FavButton(productId: p.id, size: 38))],
          flexibleSpace: FlexibleSpaceBar(background: Stack(fit: StackFit.expand, children: [
            Hero(tag: 'p-${p.id}', child: PageView(controller: _pages, onPageChanged: (i) => setState(() => _page = i), children: views)),
            Positioned(right: 14, bottom: 14, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: fade(Colors.black, .45), borderRadius: BorderRadius.circular(99)),
              child: Text('${_page + 1}/${views.length}', style: ui(12, color: Colors.white, weight: FontWeight.w700)),
            )),
            Positioned(left: 0, right: 0, bottom: 16, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(views.length, (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 250), margin: const EdgeInsets.symmetric(horizontal: 3), width: i == _page ? 18 : 6, height: 6,
              decoration: BoxDecoration(color: i == _page ? Colors.white : fade(Colors.white, .55), borderRadius: BorderRadius.circular(3)),
            )))),
          ])),
        ),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(p.name, style: ui(19, weight: FontWeight.w800, height: 1.25))),
              const SizedBox(width: 10),
              Text.rich(TextSpan(children: [
                TextSpan(text: egp(p.price), style: ui(17, weight: FontWeight.w800, color: AppColors.cognac600)),
                TextSpan(text: p.isFabric ? '/m' : '', style: ui(13, weight: FontWeight.w700, color: AppColors.cognac600)),
              ])),
            ]),
            const SizedBox(height: 6),
            RatingLine(p.rating, count: p.reviews),
            const SizedBox(height: 16),
            // three feature icons
            Row(children: [
              _feature(Icons.verified_outlined, 'High quality'),
              _feature(Icons.palette_outlined, p.isFabric ? 'Multiple colors' : 'Any fabric'),
              _feature(p.isFabric ? Icons.storefront_outlined : Icons.local_shipping_outlined, p.isFabric ? 'Available in store' : 'Pickup & delivery'),
            ]),
            const SizedBox(height: 18),
            if (p.isFabric && siblings.length > 1) ...[
              Text.rich(TextSpan(children: [TextSpan(text: 'Color: ', style: ui(13.5, weight: FontWeight.w800)), TextSpan(text: p.paletteList.isNotEmpty ? p.paletteList.first : p.color, style: ui(13.5, color: AppColors.muted))])),
              const SizedBox(height: 10),
              SizedBox(height: 44, child: ListView.separated(
                scrollDirection: Axis.horizontal, itemCount: siblings.length, separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final f = siblings[i], on = f.id == p.id;
                  return Semantics(button: true, selected: on, label: f.name, child: GestureDetector(
                    onTap: on ? null : () => Navigator.pushReplacement(context, fadeRoute(ProductScreen(productId: f.id))),
                    child: AnimatedContainer(duration: const Duration(milliseconds: 200), width: 44, height: 44,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: on ? AppColors.forest : AppColors.border, width: on ? 2.5 : 1)),
                        clipBehavior: Clip.antiAlias, child: AppImage(f.image)),
                  ));
                },
              )),
              const SizedBox(height: 18),
            ],
            Text(p.description, style: ui(13.5, color: AppColors.ink2, height: 1.55)),
            const SizedBox(height: 18),
            Text('Specifications', style: ui(15.5, weight: FontWeight.w800)),
            const SizedBox(height: 6),
            Panel(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), child: Column(children: [for (final s in specs) KeyValue(s.$1, s.$2.isEmpty ? '—' : s.$2)])),
            if (store != null) ...[
              const SizedBox(height: 14),
              Panel(
                onTap: () => Navigator.push(context, fadeRoute(StoreScreen(storeId: store.id))),
                child: Row(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(10), child: AppImage(store.logo, width: 40, height: 40)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(store.name, style: ui(14, weight: FontWeight.w800)), Text(store.subtitle, style: ui(12, color: AppColors.muted))])),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                ]),
              ),
            ],
            const SizedBox(height: 120),
          ]),
        )),
      ]),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
        child: SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              QtyStepper(value: qty, step: p.step, min: p.step, unit: p.isFabric ? ' m' : '', onChanged: (v) => setState(() => _qty = v)),
              if (p.isFabric) TextButton(onPressed: () => _estimate(p), child: Text('Estimate', style: ui(13, weight: FontWeight.w700, color: AppColors.forest))),
              const Spacer(),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('Total', style: ui(11.5, color: AppColors.muted, weight: FontWeight.w700)),
                AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: Text(egp(p.price * qty), key: ValueKey(qty), style: ui(17, weight: FontWeight.w800))),
              ]),
            ]),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: FilledButton(
              onPressed: _adding || (p.isFabric && p.stock <= 0) ? null : () => _add(p),
              child: _adding ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white)) : Text(p.isFabric && p.stock <= 0 ? 'Out of stock' : 'Add to Cart'),
            )),
          ]),
        )),
      ),
    );
  }

  Widget _feature(IconData i, String t) => Expanded(child: Column(children: [
        Icon(i, size: 22, color: AppColors.ink2),
        const SizedBox(height: 6),
        Text(t, textAlign: TextAlign.center, style: ui(11.5, color: AppColors.ink2, weight: FontWeight.w600)),
      ]));
}
