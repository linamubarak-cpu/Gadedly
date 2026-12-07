import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../screens/product_screen.dart';
import '../screens/stores_screen.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'ui.dart';

/// Product tile from the mockup catalogue: image, name, price and a round "+" quick-add button.
class ProductCard extends StatelessWidget {
  final Product p;
  final int index;
  const ProductCard(this.p, {super.key, this.index = 0});

  Future<void> _quickAdd(BuildContext context) async {
    try {
      await context.read<SessionProvider>().addToCart(p, 1);
      if (context.mounted) showSnack(context, '${p.isFabric ? '1 m of ' : ''}${p.name} added to cart');
    } catch (_) {
      if (context.mounted) showSnack(context, 'Could not add to cart. Check your connection.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) => FadeSlideIn(
        index: index,
        child: Pressable(
          onTap: () => Navigator.push(context, fadeRoute(ProductScreen(productId: p.id))),
          child: Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AppRadius.lg), border: Border.all(color: AppColors.border)),
            clipBehavior: Clip.antiAlias,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Stack(fit: StackFit.expand, children: [
                  Hero(
                    tag: 'p-${p.id}',
                    child: p.isFabric ? AppImage(p.image) : Container(color: AppColors.linen, padding: const EdgeInsets.all(8), child: FurniturePreview(shape: p.shape, fabricImage: p.image)),
                  ),
                  Positioned(right: 8, top: 8, child: FavButton(productId: p.id, size: 32)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 8, 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(height: 36, child: Align(alignment: Alignment.topLeft, child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ui(13, weight: FontWeight.w700, height: 1.3)))),
                    const SizedBox(height: 2),
                    Text('${egp(p.price)}${p.isFabric ? '/m' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(12.5, weight: FontWeight.w800, color: AppColors.forest)),
                  ])),
                  const SizedBox(width: 6),
                  Semantics(
                    button: true, label: 'Quick add ${p.name}',
                    child: InkResponse(
                      onTap: () => _quickAdd(context), radius: 22,
                      child: Container(width: 30, height: 30, decoration: const BoxDecoration(color: AppColors.forest, shape: BoxShape.circle), child: const Icon(Icons.add_rounded, color: Colors.white, size: 19)),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// Store list row from the "Fabric Stores" mockup.
class StoreRow extends StatelessWidget {
  final Shop s;
  final int index;
  const StoreRow(this.s, {super.key, this.index = 0});
  @override
  Widget build(BuildContext context) {
    final cover = context.select<CatalogProvider, String?>((c) => c.byStore(s.id).where((p) => p.isFabric).map((p) => p.image).firstOrNull);
    return FadeSlideIn(
      index: index,
      child: Panel(
        margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(10),
        onTap: () => Navigator.push(context, fadeRoute(StoreScreen(storeId: s.id))),
        child: Row(children: [
          SizedBox(
            width: 84, height: 74,
            child: Stack(children: [
              Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(12), child: AppImage(cover ?? s.logo))),
              Positioned(left: 4, bottom: 4, child: Hero(tag: 'store-${s.id}', child: Container(
                width: 30, height: 30, decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white, width: 2)),
                clipBehavior: Clip.antiAlias, child: AppImage(s.logo),
              ))),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(14.5, weight: FontWeight.w800))),
              if (s.verified) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified_rounded, size: 15, color: AppColors.success)),
            ]),
            const SizedBox(height: 2),
            Text(s.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(12, color: AppColors.muted)),
            const SizedBox(height: 5),
            RatingLine(s.rating, count: s.reviews, size: 11.5),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 2, children: [
              if (s.freeDelivery) const DeliveryTag('Free delivery'),
              if (s.offer.isNotEmpty) Text(s.offer, style: ui(11.5, color: AppColors.cognac600, weight: FontWeight.w700)),
            ]),
          ])),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ]),
      ),
    );
  }
}

/// Responsive 2-column product grid as a sliver.
Widget productGrid(List<Product> items, {EdgeInsets padding = const EdgeInsets.fromLTRB(20, 0, 20, 24)}) => SliverPadding(
      padding: padding,
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 230, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .72),
        delegate: SliverChildBuilderDelegate((_, i) => ProductCard(items[i], key: ValueKey(items[i].id), index: i), childCount: items.length),
      ),
    );
