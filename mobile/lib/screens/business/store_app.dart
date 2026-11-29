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
import '../orders_screen.dart';
import '../stores_screen.dart';
import 'biz_common.dart';

/// Mockup 12 — Fabric store business app.
class StoreShell extends StatelessWidget {
  const StoreShell({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.read<SessionProvider>();
    return ChangeNotifierProvider(
      create: (_) => BizData(s.db, Roles.store, s.linkedId),
      child: BizShell(alertsTab: 3, tabs: [
        (Icons.dashboard_outlined, Icons.dashboard_rounded, 'Dashboard', const _StoreDashboard()),
        (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Orders', const _StoreOrdersTab()),
        (Icons.grid_view_outlined, Icons.grid_view_rounded, 'Catalog', const _CatalogTab()),
        (Icons.notifications_none_rounded, Icons.notifications_rounded, 'Alerts', bizNotifications(onOpen: (c, n) {
          if (n.ref.isNotEmpty && !isBookingNote(n)) Navigator.push(c, fadeRoute(StoreOrderScreen(orderId: n.ref)));
        })),
        (Icons.person_outline_rounded, Icons.person_rounded, 'Profile', const _StoreProfile()),
      ]),
    );
  }
}

Widget _storeLogo(Shop? store, {double size = 46}) => Container(
      width: size, height: size, decoration: BoxDecoration(borderRadius: BorderRadius.circular(size * .28), border: Border.all(color: AppColors.border)),
      clipBehavior: Clip.antiAlias, child: store == null ? const Icon(Icons.storefront_outlined) : AppImage(store.logo),
    );

class _StoreDashboard extends StatelessWidget {
  const _StoreDashboard();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    final cat = context.watch<CatalogProvider>();
    final data = context.watch<BizData>();
    final store = cat.store(s.linkedId);
    final shell = BizShell.of(context);
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final live = data.orders.where((o) => !o.cancelled).toList();
    final revenue = live.fold(0.0, (t, o) => t + o.storeTotal(s.linkedId));
    final thisWeek = data.orders.where((o) => o.createdAt.isAfter(weekAgo)).length;
    final pending = data.orders.where((o) => o.active && o.status <= 1).length;
    return Scaffold(
      body: SafeArea(child: RefreshIndicator(
        onRefresh: cat.start,
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          BizHeader(avatar: _storeLogo(store), title: store?.name ?? 'Your store', subtitle: 'Store Dashboard', alertsTab: 3),
          if (data.error != null) Padding(padding: const EdgeInsets.all(20), child: Text(data.error!, style: ui(13, color: AppColors.error))),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Column(children: [
              Row(children: [
                Expanded(child: StreamBuilder<int>(
                  stream: s.db.storeViews(s.linkedId),
                  builder: (_, v) => KpiCard(label: 'Total Views', value: '${v.data ?? 0}', icon: Icons.visibility_outlined, delta: 'Store page visits'),
                )),
                const SizedBox(width: 10),
                Expanded(child: KpiCard(label: 'Total Orders', value: '${data.orders.length}', icon: Icons.receipt_long_outlined, delta: '+$thisWeek this week')),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: KpiCard(label: 'Revenue', value: egp(revenue), icon: Icons.payments_outlined, dark: true)),
                const SizedBox(width: 10),
                Expanded(child: KpiCard(label: 'Needs action', value: '$pending', icon: Icons.pending_actions_outlined, delta: pending == 0 ? 'All caught up' : 'Confirm or hand over')),
              ]),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Row(children: [
              QuickAction(Icons.add_box_outlined, 'Add Fabric', () => Navigator.push(context, fadeRoute(ProductEditor(storeId: s.linkedId)))),
              QuickAction(Icons.inventory_2_outlined, 'Manage Orders', () => shell?.go(1), badge: pending),
              QuickAction(Icons.grid_view_outlined, 'Catalog', () => shell?.go(2)),
              QuickAction(Icons.bar_chart_rounded, 'Analytics', () => Navigator.push(context, fadeRoute(ChangeNotifierProvider.value(value: data, child: const StoreAnalyticsScreen())))),
            ]),
          ),
          SectionTitle('Recent Orders', action: 'View All', onAction: () => shell?.go(1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: data.loading
                ? const Shimmer(height: 80)
                : data.orders.isEmpty
                    ? Panel(child: Text('No orders yet. Orders from customers appear here instantly — try placing one from the customer demo account.', style: ui(13, color: AppColors.muted)))
                    : Column(children: [
                        for (final o in data.orders.take(5)) OrderRow(o, subtitle: '${o.customerName} · ${o.items.where((i) => i.storeId == s.linkedId).length} item(s) · ${egp(o.storeTotal(s.linkedId))}',
                            onTap: () => Navigator.push(context, fadeRoute(StoreOrderScreen(orderId: o.id)))),
                      ]),
          ),
        ]),
      )),
    );
  }
}

class _StoreOrdersTab extends StatefulWidget {
  const _StoreOrdersTab();
  @override
  State<_StoreOrdersTab> createState() => _StoreOrdersTabState();
}

class _StoreOrdersTabState extends State<_StoreOrdersTab> {
  String _filter = 'New';
  @override
  Widget build(BuildContext context) {
    final data = context.watch<BizData>();
    final storeId = context.read<SessionProvider>().linkedId;
    final list = switch (_filter) {
      'New' => data.orders.where((o) => o.active && o.status == 0).toList(),
      'In progress' => data.orders.where((o) => o.active && o.status > 0).toList(),
      'Delivered' => data.deliveredOrders,
      'Cancelled' => data.orders.where((o) => o.cancelled).toList(),
      _ => data.orders,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Manage Orders')),
      body: Column(children: [
        PillChips(options: const ['New', 'In progress', 'Delivered', 'Cancelled', 'All'], selected: _filter, onSelected: (f) => setState(() => _filter = f)),
        const SizedBox(height: 12),
        Expanded(child: data.loading
            ? const Center(child: CircularProgressIndicator())
            : list.isEmpty
                ? EmptyState(icon: Icons.inbox_outlined, title: 'No $_filter orders'.replaceAll('No All', 'No'), text: 'Orders move between these tabs as you confirm and hand them over.')
                : ListView.builder(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), itemCount: list.length, itemBuilder: (_, i) {
                    final o = list[i];
                    return FadeSlideIn(index: i, child: OrderRow(o, subtitle: '${o.customerName} · ${egp(o.storeTotal(storeId))}', onTap: () => Navigator.push(context, fadeRoute(StoreOrderScreen(orderId: o.id)))));
                  })),
      ]),
    );
  }
}

/// Store view of one order: confirm, assign craftsman, hand over, decline, message.
class StoreOrderScreen extends StatelessWidget {
  final String orderId;
  const StoreOrderScreen({super.key, required this.orderId});
  @override
  Widget build(BuildContext context) {
    final s = context.read<SessionProvider>();
    return DocView<AppOrder>(
      title: 'Order',
      stream: s.db.order(orderId),
      parse: (snap) => AppOrder.fromDoc(snap),
      builder: (context, o) {
        final cat = context.watch<CatalogProvider>();
        final store = cat.store(s.linkedId);
        final storeTurn = o.active && OrderStatus.actorFor(o.status) == 'store';
        Future<void> run(Future<void> Function() f, String ok) async {
          try { await f(); if (context.mounted) showSnack(context, ok); } catch (e) { if (context.mounted) showSnack(context, AuthService.message(e), error: true); }
        }
        return Scaffold(
          appBar: simpleBar(context, 'Order #${o.shortId}'),
          body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            Panel(child: Row(children: [
              CircleAvatar(backgroundColor: AppColors.cognac100, child: Text(o.customerName.isEmpty ? '?' : o.customerName[0], style: ui(15, weight: FontWeight.w800, color: AppColors.cognac600))),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.customerName, style: ui(15, weight: FontWeight.w800)),
                Text('Placed ${shortDate(o.createdAt)}', style: ui(12, color: AppColors.muted)),
              ])),
              statusChip(o),
            ])),
            const SizedBox(height: 12),
            if (storeTurn && o.status == 0) ...[
              Row(children: [
                Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: AppColors.error), onPressed: () => run(() => s.db.cancelOrder(o, by: Roles.store), 'Order declined — customer notified'), child: const Text('Decline'))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton(onPressed: () => run(() => s.db.advanceOrder(o), 'Order confirmed — customer notified'), child: const Text('Confirm order'))),
              ]),
              const SizedBox(height: 12),
            ],
            if (o.active && o.status <= 1) Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Craftsman', style: ui(14, weight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(o.craftsmanId.isEmpty ? 'Choose who will collect the fabric and do the work.' : '${o.craftsmanName} is assigned. You can still change it.', style: ui(12.5, color: AppColors.muted)),
              const SizedBox(height: 10),
              SizedBox(height: 112, child: ListView.separated(
                scrollDirection: Axis.horizontal, itemCount: cat.people.length, separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final p = cat.people[i], on = p.id == o.craftsmanId;
                  return GestureDetector(
                    onTap: on ? null : () => run(() => s.db.assignCraftsman(o, p), '${p.name} assigned'),
                    child: SizedBox(width: 76, child: Column(mainAxisSize: MainAxisSize.min, children: [
                      AnimatedContainer(duration: const Duration(milliseconds: 200), padding: const EdgeInsets.all(2), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? AppColors.forest : Colors.transparent, width: 3)),
                          child: ClipOval(child: AppImage(p.photo, width: 54, height: 54))),
                      const SizedBox(height: 4),
                      Text(p.name.split(' ').first, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(11.5, weight: on ? FontWeight.w800 : FontWeight.w600, height: 1.2)),
                      Text(p.storeId == s.linkedId ? 'Your team' : (cat.store(p.storeId)?.name.split(' ').first ?? ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(9.5, color: AppColors.muted, height: 1.2)),
                    ])),
                  );
                },
              )),
              if (o.status == 1) ...[
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: FilledButton.icon(
                  onPressed: o.craftsmanId.isEmpty ? null : () => run(() => s.db.advanceOrder(o), 'Fabric handed to ${o.craftsmanName}'),
                  icon: const Icon(Icons.content_cut_rounded, size: 18), label: Text(o.craftsmanId.isEmpty ? 'Assign a craftsman first' : 'Fabric cut · hand to ${o.craftsmanName.split(' ').first}'),
                )),
              ],
            ])),
            if (o.active && o.status >= 2) Panel(color: AppColors.forest100, child: Row(children: [
              const Icon(Icons.handyman_outlined, color: AppColors.forest),
              const SizedBox(width: 10),
              Expanded(child: Text('${o.craftsmanName.isEmpty ? 'The craftsman' : o.craftsmanName} is handling the next steps. You’ll be notified when it’s delivered.', style: ui(12.5, weight: FontWeight.w600, color: AppColors.forest))),
            ])),
            const SizedBox(height: 14),
            Text('Tracking', style: ui(14, weight: FontWeight.w800)),
            const SizedBox(height: 10),
            OrderTimeline(o),
            const SizedBox(height: 8),
            OrderItemsPanel(o, storeId: s.linkedId),
            const SizedBox(height: 12),
            ChatThread(messages: o.messages, me: 'provider', emptyText: 'Message ${o.customerName} about this order.',
                onSend: (t) => s.db.sendOrderMessage(o, ChatMessage(from: 'provider', name: store?.name ?? 'Store', text: t, at: DateTime.now()))),
          ]),
        );
      },
    );
  }
}

class _CatalogTab extends StatefulWidget {
  const _CatalogTab();
  @override
  State<_CatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends State<_CatalogTab> {
  final _q = TextEditingController();
  String _group = 'All';
  @override
  void dispose() { _q.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final storeId = context.read<SessionProvider>().linkedId;
    final cat = context.watch<CatalogProvider>();
    final items = cat.byStore(storeId).where((p) => p.inGroup(_group) && (_q.text.isEmpty || p.name.toLowerCase().contains(_q.text.toLowerCase()))).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Catalog')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, fadeRoute(ProductEditor(storeId: storeId))),
        backgroundColor: AppColors.forest, foregroundColor: Colors.white, icon: const Icon(Icons.add_rounded), label: const Text('Add fabric'),
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: SearchBox(hint: 'Search your products', controller: _q, onChanged: (_) => setState(() {}))),
        PillChips(options: const ['All', 'Upholstery', 'Curtains', 'Cushions', 'Furniture'], selected: _group, onSelected: (g) => setState(() => _group = g)),
        const SizedBox(height: 10),
        Expanded(child: cat.loading
            ? const Center(child: CircularProgressIndicator())
            : items.isEmpty
                ? const EmptyState(icon: Icons.inventory_2_outlined, title: 'No products here', text: 'Add your first fabric with the button below.')
                : ListView.builder(padding: const EdgeInsets.fromLTRB(20, 0, 20, 96), itemCount: items.length, itemBuilder: (_, i) {
                    final p = items[i];
                    final low = p.isFabric && p.stock < 60;
                    return FadeSlideIn(index: i, child: Panel(
                      margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(10),
                      onTap: () => Navigator.push(context, fadeRoute(ProductEditor(storeId: storeId, product: p))),
                      child: Row(children: [
                        ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 60, height: 60, child: p.isFabric ? AppImage(p.image) : Container(color: AppColors.linen, padding: const EdgeInsets.all(4), child: FurniturePreview(shape: p.shape, fabricImage: p.image)))),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(14, weight: FontWeight.w800)),
                          Text('${egp(p.price)}${p.isFabric ? '/m' : ''} · ${p.category}', style: ui(12, color: AppColors.muted)),
                          if (p.isFabric) Text('${p.stock % 1 == 0 ? p.stock.toInt() : p.stock} m in stock', style: ui(11.5, weight: FontWeight.w700, color: low ? AppColors.warning : AppColors.success)),
                        ])),
                        const Icon(Icons.edit_outlined, size: 19, color: AppColors.muted),
                      ]),
                    ));
                  })),
      ]),
    );
  }
}

/// Add or edit a fabric listing. Images are picked from the bundled swatch library (no Firebase Storage needed).
class ProductEditor extends StatefulWidget {
  final String storeId;
  final Product? product;
  const ProductEditor({super.key, required this.storeId, this.product});
  @override
  State<ProductEditor> createState() => _ProductEditorState();
}

class _ProductEditorState extends State<ProductEditor> {
  final _form = GlobalKey<FormState>();
  late final Product? p = widget.product;
  late final _name = TextEditingController(text: p?.name ?? '');
  late final _price = TextEditingController(text: p == null ? '' : p!.price.toStringAsFixed(0));
  late final _type = TextEditingController(text: p?.type ?? '');
  late final _palette = TextEditingController(text: p?.palette ?? '');
  late final _desc = TextEditingController(text: p?.description ?? '');
  late final _comp = TextEditingController(text: p?.composition ?? '');
  late final _stock = TextEditingController(text: p == null ? '' : p!.stock.toStringAsFixed(p!.stock % 1 == 0 ? 0 : 1));
  late String _category = p?.category.isNotEmpty == true && p!.isFabric ? p!.category : 'Weave';
  late String _color = p?.color.isNotEmpty == true ? p!.color : 'Neutral';
  late String _use = p?.use.isNotEmpty == true && p!.isFabric ? p!.use : 'Upholstery';
  late String _image = p?.image ?? 'assets/images/fabrics/f03.jpg';
  bool _saving = false;

  static const _cats = ['Jacquard', 'Velvet', 'Satin', 'Weave', 'Stripe', 'Linen', 'Bouclé'];
  static const _colors = ['Neutral', 'Gold', 'Grey', 'Brown', 'Blue', 'Purple', 'Red', 'Green', 'Teal', 'Pink', 'Orange'];
  static const _uses = ['Upholstery', 'Upholstery & Curtains', 'Upholstery & Cushions', 'Cushions & Curtains', 'Curtains & Upholstery'];
  static final _swatches = List.generate(25, (i) => 'assets/images/fabrics/f${(i + 1).toString().padLeft(2, '0')}.jpg');

  @override
  void dispose() { for (final c in [_name, _price, _type, _palette, _desc, _comp, _stock]) { c.dispose(); } super.dispose(); }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = context.read<SessionProvider>();
    setState(() => _saving = true);
    final base = p;
    final product = Product(
      id: base?.id ?? '', kind: base?.kind ?? 'fabric', name: _name.text.trim(), category: base != null && !base.isFabric ? 'Furniture' : _category,
      storeId: widget.storeId, image: _image, description: _desc.text.trim(), price: double.parse(_price.text.trim()), rating: base?.rating ?? 4.7,
      reviews: base?.reviews ?? 0, type: _type.text.trim(), palette: _palette.text.trim(), color: _color, composition: _comp.text.trim(),
      use: base != null && !base.isFabric ? 'Furniture' : _use, width: base?.width ?? 140, weight: base?.weight ?? 0, rubs: base?.rubs ?? 0,
      stock: double.parse(_stock.text.trim()), shape: base?.shape ?? '', fabricId: base?.fabricId ?? '', meters: base?.meters ?? 0, labor: base?.labor ?? 0, days: base?.days ?? 0,
    );
    try {
      await s.db.saveProduct(product, isNew: base == null);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, base == null ? '${product.name} is now live in the marketplace' : 'Changes saved');
    } catch (e) {
      if (mounted) showSnack(context, AuthService.message(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: Text('Delete ${p!.name}?'), content: const Text('It will be removed from the marketplace. Existing orders keep their copy.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete', style: TextStyle(color: AppColors.error)))],
    ));
    if (ok != true || !mounted) return;
    try {
      await context.read<SessionProvider>().db.deleteProduct(p!.id);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Product deleted');
    } catch (e) {
      if (mounted) showSnack(context, AuthService.message(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final furniture = p != null && !p!.isFabric;
    String? req(String? v) => (v == null || v.trim().length < 2) ? 'Required' : null;
    String? numV(String? v) => (double.tryParse((v ?? '').trim()) ?? -1) < 0 ? 'Enter a number' : null;
    return Scaffold(
      appBar: simpleBar(context, p == null ? 'Add Fabric' : 'Edit Product', actions: [if (p != null) IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error), onPressed: _delete)]),
      body: Form(key: _form, child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        Center(child: Container(
          width: 150, height: 150, decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.lg), border: Border.all(color: AppColors.border)),
          clipBehavior: Clip.antiAlias,
          child: furniture ? Container(color: AppColors.linen, padding: const EdgeInsets.all(10), child: FurniturePreview(shape: p!.shape, fabricImage: _image)) : AppImage(_image),
        )),
        const SizedBox(height: 12),
        Text(furniture ? 'Fabric used' : 'Photo', style: ui(13.5, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        SizedBox(height: 56, child: ListView.separated(
          scrollDirection: Axis.horizontal, itemCount: _swatches.length, separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final img = _swatches[i], on = img == _image;
            return GestureDetector(onTap: () => setState(() => _image = img), child: AnimatedContainer(
              duration: const Duration(milliseconds: 180), width: 56, height: 56,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: on ? AppColors.forest : AppColors.border, width: on ? 3 : 1)),
              clipBehavior: Clip.antiAlias, child: AppImage(img),
            ));
          },
        )),
        const SizedBox(height: 16),
        TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. Midnight Botanical Jacquard'), validator: req),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextFormField(controller: _price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: furniture ? 'Price (EGP)' : 'Price per meter (EGP)'), validator: numV)),
          const SizedBox(width: 10),
          Expanded(child: TextFormField(controller: _stock, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: furniture ? 'Available' : 'Stock (meters)'), validator: numV)),
        ]),
        const SizedBox(height: 12),
        if (!furniture) ...[
          DropdownButtonFormField<String>(value: _category, decoration: const InputDecoration(labelText: 'Category'), items: [for (final c in _cats) DropdownMenuItem(value: c, child: Text(c))], onChanged: (v) => setState(() => _category = v ?? _category)),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(value: _use, decoration: const InputDecoration(labelText: 'Best for'), items: [for (final u in _uses) DropdownMenuItem(value: u, child: Text(u))], onChanged: (v) => setState(() => _use = v ?? _use)),
          const SizedBox(height: 12),
        ],
        DropdownButtonFormField<String>(value: _colors.contains(_color) ? _color : 'Neutral', decoration: const InputDecoration(labelText: 'Colour family'), items: [for (final c in _colors) DropdownMenuItem(value: c, child: Text(c))], onChanged: (v) => setState(() => _color = v ?? _color)),
        const SizedBox(height: 12),
        TextFormField(controller: _type, decoration: const InputDecoration(labelText: 'Fabric type', hintText: 'e.g. Heavy Floral Tapestry Jacquard'), validator: req),
        const SizedBox(height: 12),
        TextFormField(controller: _palette, decoration: const InputDecoration(labelText: 'Colour palette', hintText: 'e.g. Deep Plum, Burgundy, Antique Gold')),
        const SizedBox(height: 12),
        TextFormField(controller: _comp, decoration: const InputDecoration(labelText: 'Composition', hintText: 'e.g. 60% Cotton, 40% Polyester')),
        const SizedBox(height: 12),
        TextFormField(controller: _desc, maxLines: 4, decoration: const InputDecoration(labelText: 'Description'), validator: (v) => (v == null || v.trim().length < 15) ? 'Please write at least a sentence.' : null),
        const SizedBox(height: 18),
        FilledButton(onPressed: _saving ? null : _save, child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white)) : Text(p == null ? 'Publish to marketplace' : 'Save changes')),
      ])),
    );
  }
}

class StoreAnalyticsScreen extends StatelessWidget {
  const StoreAnalyticsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final storeId = context.read<SessionProvider>().linkedId;
    final data = context.watch<BizData>();
    final live = data.orders.where((o) => !o.cancelled).toList();
    final revenue = live.fold(0.0, (t, o) => t + o.storeTotal(storeId));
    final avg = live.isEmpty ? 0.0 : revenue / live.length;
    final delivered = data.deliveredOrders.length;
    // revenue per product
    final byProduct = <String, double>{};
    for (final o in live) {
      for (final i in o.items.where((i) => i.storeId == storeId)) { byProduct[i.name] = (byProduct[i.name] ?? 0) + i.total; }
    }
    final top = byProduct.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maxV = top.isEmpty ? 1.0 : top.first.value;
    // orders per day (last 7 days)
    final days = List.generate(7, (i) { final d = DateTime.now().subtract(Duration(days: 6 - i)); return DateTime(d.year, d.month, d.day); });
    final perDay = [for (final d in days) data.orders.where((o) => o.createdAt.year == d.year && o.createdAt.month == d.month && o.createdAt.day == d.day).length];
    final maxDay = perDay.fold(1, (m, v) => v > m ? v : m);
    const wd = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Scaffold(
      appBar: simpleBar(context, 'Analytics'),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        Row(children: [
          Expanded(child: KpiCard(label: 'Revenue', value: egp(revenue), icon: Icons.payments_outlined, dark: true)),
          const SizedBox(width: 10),
          Expanded(child: KpiCard(label: 'Avg. order', value: egp(avg.round()), icon: Icons.shopping_basket_outlined)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: KpiCard(label: 'Orders', value: '${data.orders.length}', icon: Icons.receipt_long_outlined)),
          const SizedBox(width: 10),
          Expanded(child: KpiCard(label: 'Delivered', value: '$delivered', icon: Icons.task_alt_rounded, delta: live.isEmpty ? null : '${(delivered / live.length * 100).round()}% of orders')),
        ]),
        const SizedBox(height: 18),
        Text('Orders · last 7 days', style: ui(14, weight: FontWeight.w800)),
        const SizedBox(height: 10),
        Panel(child: SizedBox(height: 140, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < 7; i++) Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            Text('${perDay[i]}', style: ui(11, weight: FontWeight.w800)),
            const SizedBox(height: 4),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: perDay[i] / maxDay), duration: Duration(milliseconds: 500 + i * 80), curve: Curves.easeOutCubic,
              builder: (_, v, __) => Container(width: 22, height: 4 + 86 * v, decoration: BoxDecoration(color: AppColors.forest, borderRadius: BorderRadius.circular(6))),
            ),
            const SizedBox(height: 6),
            Text(wd[days[i].weekday - 1], style: ui(11, color: AppColors.muted)),
          ])),
        ]))),
        const SizedBox(height: 18),
        Text('Top products', style: ui(14, weight: FontWeight.w800)),
        const SizedBox(height: 10),
        if (top.isEmpty) Text('Sales by product will appear after your first order.', style: ui(13, color: AppColors.muted)),
        for (final e in top.take(6)) Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(12.5, weight: FontWeight.w700))), Text(egp(e.value), style: ui(12.5, weight: FontWeight.w800))]),
            const SizedBox(height: 4),
            ClipRRect(borderRadius: BorderRadius.circular(4), child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: e.value / maxV), duration: const Duration(milliseconds: 700),
              builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 7, backgroundColor: AppColors.border, color: AppColors.cognac),
            )),
          ]),
        ),
      ]),
    );
  }
}

class _StoreProfile extends StatelessWidget {
  const _StoreProfile();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    final store = context.watch<CatalogProvider>().store(s.linkedId);
    return BizProfileScreen(
      avatar: _storeLogo(store, size: 58), title: store?.name ?? 'Store', roleLabel: 'Fabric store',
      extra: [
        (Icons.storefront_outlined, 'View public store page', () { if (store != null) Navigator.push(context, fadeRoute(StoreScreen(storeId: store.id))); }),
        (Icons.edit_outlined, 'Edit store info', () { if (store != null) _editStore(context, s, store); }),
      ],
    );
  }

  void _editStore(BuildContext context, SessionProvider s, Shop store) {
    final sub = TextEditingController(text: store.subtitle), offer = TextEditingController(text: store.offer), hours = TextEditingController(text: store.hours), phone = TextEditingController(text: store.phone);
    var free = store.freeDelivery;
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: AppColors.bg, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 18),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Store info', style: ui(18, weight: FontWeight.w800)),
          const SizedBox(height: 12),
          TextField(controller: sub, decoration: const InputDecoration(labelText: 'Short description')),
          const SizedBox(height: 10),
          TextField(controller: offer, decoration: const InputDecoration(labelText: 'Current offer (optional)', hintText: 'e.g. 10% off first order')),
          const SizedBox(height: 10),
          TextField(controller: hours, decoration: const InputDecoration(labelText: 'Opening hours')),
          const SizedBox(height: 10),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
          SwitchListTile(value: free, onChanged: (v) => set(() => free = v), contentPadding: EdgeInsets.zero, activeColor: AppColors.forest, title: Text('Free delivery', style: ui(14, weight: FontWeight.w700))),
          FilledButton(onPressed: () async {
            await s.db.updateStore(store.id, {'subtitle': sub.text.trim(), 'offer': offer.text.trim(), 'hours': hours.text.trim(), 'phone': phone.text.trim(), 'freeDelivery': free});
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted) showSnack(context, 'Store info updated — customers see it now');
          }, child: const Text('Save')),
        ])),
      )),
    );
  }
}
