import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/cards.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'cart_screen.dart';
import 'craftsmen_screen.dart';
import 'designers_screen.dart';
import 'notifications_screen.dart';
import 'search_screen.dart';
import 'shell.dart';

/// Mockup 2 — Home.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<CatalogProvider>();
    final s = context.watch<SessionProvider>();
    final shell = ShellController.of(context);

    final tiles = [
      _Tile(Icons.storefront_outlined, 'Browse Fabric Stores', 'Explore thousands of fabrics from top stores', AppColors.tintBeige, AppColors.cognac600, () => shell.go(1)),
      _Tile(Icons.smart_toy_outlined, 'Renovation Assistant', 'Describe your furniture and get personalized help', AppColors.tintGreen, AppColors.forest, () => shell.go(2)),
      _Tile(Icons.handyman_outlined, 'Book a Craftsman', 'Find trusted craftsmen near you', AppColors.tintRose, const Color(0xFFC0614A), () => Navigator.push(context, fadeRoute(const CraftsmenScreen()))),
      _Tile(Icons.design_services_outlined, 'Interior Designers', 'Get professional advice and custom designs', AppColors.tintBlue, const Color(0xFF3F6E78), () => Navigator.push(context, fadeRoute(const DesignersScreen()))),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.forest,
          onRefresh: cat.start,
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
              child: Row(children: [
                const Icon(Icons.location_on_outlined, size: 18, color: AppColors.forest),
                const SizedBox(width: 4),
                Text('Cairo', style: ui(14, weight: FontWeight.w700)),
                const Spacer(),
                BadgeIcon(icon: Icons.notifications_none_rounded, count: s.unread, label: 'Notifications', onTap: () => Navigator.push(context, fadeRoute(const NotificationsScreen()))),
                BadgeIcon(icon: Icons.shopping_bag_outlined, count: s.cartCount, label: 'Cart', onTap: () => Navigator.push(context, fadeRoute(const CartScreen()))),
              ]),
            )),
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: SearchBox(hint: 'Search for fabrics, stores, craftsmen...', onTap: () => Navigator.push(context, fadeRoute(const SearchScreen()))),
            )),

            // hero banner
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: FadeSlideIn(child: Container(
                height: 170,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.lg), boxShadow: AppShadows.soft),
                clipBehavior: Clip.antiAlias,
                child: Stack(fit: StackFit.expand, children: [
                  const _DriftingPhoto('assets/images/brand/hero-sofa.jpg'),
                  DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [fade(const Color(0xFF2B2016), .82), fade(const Color(0xFF2B2016), .15)]))),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Give your furniture\na new life', style: display(22, color: Colors.white, weight: FontWeight.w500)),
                      const SizedBox(height: 6),
                      Text('New fabrics • Skilled craftsmen • Expert guidance', style: ui(11.5, color: fade(Colors.white, .85))),
                      const Spacer(),
                      SizedBox(height: 34, child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.forest, minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                        onPressed: () => shell.go(1), child: Text('Start Now', style: ui(13, weight: FontWeight.w800, color: AppColors.forest)),
                      )),
                    ]),
                  ),
                ]),
              )),
            )),
            const SliverToBoxAdapter(child: SizedBox(height: 14)),

            // feature tiles
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList.separated(
                itemCount: tiles.length, separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => FadeSlideIn(index: i + 1, child: tiles[i]),
              ),
            ),

            SliverToBoxAdapter(child: SectionTitle('Shop by category', action: 'See all', onAction: () => Navigator.push(context, fadeRoute(const SearchScreen())))),
            SliverToBoxAdapter(child: PillChips(options: cat.categories, selected: '', onSelected: (c) => Navigator.push(context, fadeRoute(SearchScreen(category: c))))),

            SliverToBoxAdapter(child: SectionTitle('Featured Fabrics', action: 'View All', onAction: () => Navigator.push(context, fadeRoute(const SearchScreen())))),
            if (cat.loading)
              SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 20), sliver: SliverGrid.count(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .72, children: List.generate(4, (_) => const Shimmer())))
            else if (cat.error != null && cat.products.isEmpty)
              SliverToBoxAdapter(child: EmptyState(icon: Icons.cloud_off_rounded, title: 'Couldn’t load the catalogue', text: cat.error!, action: 'Try again', onAction: cat.start))
            else ...[
              productGrid(cat.fabrics.take(6).toList(), padding: const EdgeInsets.symmetric(horizontal: 20)),
              SliverToBoxAdapter(child: SectionTitle('Furniture ideas', action: 'View All', onAction: () => Navigator.push(context, fadeRoute(const SearchScreen(category: 'Furniture'))))),
              SliverToBoxAdapter(child: SizedBox(
                height: 230,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20), scrollDirection: Axis.horizontal, itemCount: cat.furniture.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => SizedBox(width: 165, child: ProductCard(cat.furniture[i], index: i)),
                ),
              )),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ]),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final Color bg, fg;
  final VoidCallback onTap;
  const _Tile(this.icon, this.title, this.subtitle, this.bg, this.fg, this.onTap);
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.lg)),
          child: Row(children: [
            Container(width: 52, height: 52, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: fg, size: 26)),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ui(14.5, weight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(subtitle, style: ui(12, color: AppColors.muted)),
            ])),
            Icon(Icons.chevron_right_rounded, color: fade(AppColors.ink, .35)),
          ]),
        ),
      );
}

class _DriftingPhoto extends StatefulWidget {
  final String asset;
  const _DriftingPhoto(this.asset);
  @override
  State<_DriftingPhoto> createState() => _DriftingPhotoState();
}

class _DriftingPhotoState extends State<_DriftingPhoto> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 18))..repeat(reverse: true);
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) => Transform.scale(scale: 1.05 + .1 * Curves.easeInOut.transform(_c.value), alignment: Alignment(.5, -.3 + .5 * _c.value), child: child),
        child: Image.asset(widget.asset, fit: BoxFit.cover),
      );
}
