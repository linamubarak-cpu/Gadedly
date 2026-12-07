import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/firebase_services.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'orders_screen.dart';
import 'search_screen.dart';

/// Shopping cart: update quantities, remove items, see the total.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    final cat = context.watch<CatalogProvider>();
    return Scaffold(
      appBar: simpleBar(context, 'My Cart'),
      body: s.cart.isEmpty
          ? EmptyState(icon: Icons.shopping_bag_outlined, title: 'Your cart is empty', text: 'Add fabric by the meter or a made-to-order furniture piece.', action: 'Browse fabrics', onAction: () => Navigator.pushReplacement(context, fadeRoute(const SearchScreen())))
          : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 20), children: [
              for (var i = 0; i < s.cart.length; i++) FadeSlideIn(index: i, child: _CartLine(item: s.cart[i], product: cat.product(s.cart[i].productId))),
              const SizedBox(height: 6),
              Panel(child: Column(children: [
                KeyValue('Subtotal', egp(s.subtotal)), KeyValue('Delivery fee', egp(s.delivery)), KeyValue('Platform fee (8%)', egp(s.platformFee)),
                const Divider(height: 18), KeyValue('Total', egp(s.total), bold: true),
              ])),
            ]),
      bottomNavigationBar: s.cart.isEmpty ? null : Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
        child: SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: FilledButton(onPressed: () => Navigator.push(context, fadeRoute(const CheckoutScreen())), child: Text('Checkout · ${egp(s.total)}')),
        )),
      ),
    );
  }
}

class _CartLine extends StatelessWidget {
  final CartItem item;
  final Product? product;
  const _CartLine({required this.item, this.product});
  @override
  Widget build(BuildContext context) {
    final s = context.read<SessionProvider>();
    final step = item.isFabric ? .5 : 1.0;
    return Dismissible(
      key: ValueKey(item.productId),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 24), margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: AppColors.errorBg, borderRadius: BorderRadius.circular(AppRadius.lg)),
        child: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
      ),
      onDismissed: (_) { s.remove(item); showSnack(context, '${item.name} removed'); },
      child: Panel(
        margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(10),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(width: 72, height: 72, child: item.isFabric || product == null ? AppImage(item.image) : Container(color: AppColors.linen, padding: const EdgeInsets.all(4), child: FurniturePreview(shape: product!.shape, fabricImage: item.image))),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ui(13.5, weight: FontWeight.w800)),
            Text('${egp(item.price)}${item.isFabric ? '/m' : ' each'}', style: ui(12, color: AppColors.muted)),
            const SizedBox(height: 6),
            Row(children: [
              QtyStepper(value: item.qty, step: step, min: step, unit: item.isFabric ? ' m' : '', onChanged: (v) => s.setQty(item, v)),
              const Spacer(),
              Flexible(child: Text(egp(item.total), style: ui(13.5, weight: FontWeight.w800))),
            ]),
          ])),
          IconButton(onPressed: () => s.remove(item), icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.muted), tooltip: 'Remove'),
        ]),
      ),
    );
  }
}

/// Mockup 9 — Order summary & payment (Cart → Address → Payment → Confirm).
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  final _newAddress = TextEditingController(), _notes = TextEditingController(), _card = TextEditingController(), _exp = TextEditingController(), _cvc = TextEditingController();
  late final _phone = TextEditingController(text: context.read<SessionProvider>().profile?.phone ?? '');
  String? _address; // selected saved address; null = new address
  late String _method = context.read<SessionProvider>().profile?.defaultPayment ?? 'card';
  bool _busy = false, _save = true;

  @override
  void initState() {
    super.initState();
    final saved = context.read<SessionProvider>().addresses;
    if (saved.isNotEmpty) _address = saved.first;
  }

  @override
  void dispose() { for (final c in [_newAddress, _notes, _card, _exp, _cvc, _phone]) { c.dispose(); } super.dispose(); }

  String get _finalAddress => (_address ?? _newAddress.text).trim();
  int get _step => _finalAddress.length < 8 ? 1 : _phone.text.trim().length < 7 ? 1 : 2;

  Future<void> _pay() async {
    if (!_form.currentState!.validate()) return;
    final s = context.read<SessionProvider>();
    setState(() => _busy = true);
    try {
      final id = await s.db.placeOrder(uid: s.uid, customerName: s.displayName, items: List.of(s.cart), address: _finalAddress, phone: _phone.text.trim(), payment: _method, notes: _notes.text.trim(), delivery: s.delivery);
      if (_address == null && _save) s.addAddress(_finalAddress);
      s.db.updateProfile(s.uid, {'phone': _phone.text.trim(), 'defaultPayment': _method});
      if (!mounted) return;
      Navigator.pushReplacement(context, fadeRoute(OrderSuccessScreen(orderId: id)));
    } catch (e) {
      if (mounted) showSnack(context, AuthService.message(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    return Scaffold(
      appBar: simpleBar(context, 'Order Summary'),
      body: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
          StepIndicator(steps: const ['Cart', 'Address', 'Payment', 'Confirm'], current: _step),
          const SizedBox(height: 20),
          Text('Items', style: ui(15, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          ...s.cart.map((i) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(10), child: AppImage(i.image, width: 50, height: 50)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(i.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(13.5, weight: FontWeight.w700)),
                  Text('${egp(i.price)}${i.isFabric ? '/m' : ''}  ×  ${qtyLabel(i.qty, i.isFabric).replaceFirst('× ', '')}', style: ui(12, color: AppColors.muted)),
                ])),
                Text(egp(i.total), style: ui(13.5, weight: FontWeight.w800)),
              ]))),
          const Divider(height: 22),
          KeyValue('Subtotal', egp(s.subtotal)), KeyValue('Delivery fee', egp(s.delivery)), KeyValue('Platform fee', egp(s.platformFee)),
          const SizedBox(height: 4),
          KeyValue('Total', egp(s.total), bold: true),
          const SizedBox(height: 22),

          Text('Delivery address', style: ui(15, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final a in s.addresses) _radio(a, _address == a, () => setState(() => _address = a), icon: Icons.location_on_outlined),
          _radio('New address', _address == null, () => setState(() => _address = null), icon: Icons.add_location_alt_outlined),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            child: _address != null ? const SizedBox(width: double.infinity) : Column(children: [
              const SizedBox(height: 8),
              TextFormField(controller: _newAddress, maxLines: 2, decoration: const InputDecoration(hintText: 'Building, street, area, city', prefixIcon: Icon(Icons.home_outlined)),
                  validator: (v) => _address == null && (v == null || v.trim().length < 8) ? 'Please enter your full delivery address.' : null),
              CheckboxListTile(value: _save, onChanged: (v) => setState(() => _save = v ?? true), contentPadding: EdgeInsets.zero, dense: true, controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.forest, title: Text('Save this address', style: ui(13))),
            ]),
          ),
          const SizedBox(height: 8),
          TextFormField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(hintText: 'Phone number', prefixIcon: Icon(Icons.phone_outlined)),
              validator: (v) => (v == null || !RegExp(r'^[+\d][\d\s-]{6,}$').hasMatch(v.trim())) ? 'Please enter a valid phone number.' : null),
          const SizedBox(height: 10),
          TextFormField(controller: _notes, decoration: const InputDecoration(hintText: 'Notes for the store (optional)', prefixIcon: Icon(Icons.sticky_note_2_outlined))),
          const SizedBox(height: 22),

          Text('Payment Method', style: ui(15, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          _radio('Card', _method == 'card', () => setState(() => _method = 'card'), trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('VISA', style: ui(13, weight: FontWeight.w900, color: const Color(0xFF1A1F71)).copyWith(fontStyle: FontStyle.italic)),
            const SizedBox(width: 8),
            SizedBox(width: 30, height: 18, child: Stack(children: [
              Positioned(left: 0, child: Container(width: 18, height: 18, decoration: const BoxDecoration(color: Color(0xFFEB001B), shape: BoxShape.circle))),
              Positioned(left: 11, child: Container(width: 18, height: 18, decoration: BoxDecoration(color: fade(const Color(0xFFF79E1B), .9), shape: BoxShape.circle))),
            ])),
          ])),
          _radio('Cash on Delivery', _method == 'cod', () => setState(() => _method = 'cod')),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            child: _method != 'card' ? const SizedBox(width: double.infinity) : Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(children: [
                TextFormField(controller: _card, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Card number', prefixIcon: Icon(Icons.credit_card_rounded)),
                    validator: (v) => _method == 'card' && (v ?? '').replaceAll(RegExp(r'\s'), '').length != 16 ? 'Card number must be 16 digits.' : null),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: TextFormField(controller: _exp, keyboardType: TextInputType.datetime, decoration: const InputDecoration(hintText: 'MM/YY'), validator: (v) {
                    if (_method != 'card') return null;
                    final m = RegExp(r'^(\d{2})/(\d{2})$').firstMatch(v ?? '');
                    if (m == null) return 'Use MM/YY';
                    final mm = int.parse(m[1]!), yy = int.parse(m[2]!);
                    if (mm < 1 || mm > 12) return 'Invalid month';
                    if (DateTime(2000 + yy, mm + 1).isBefore(DateTime.now())) return 'Card expired';
                    return null;
                  })),
                  const SizedBox(width: 10),
                  Expanded(child: TextFormField(controller: _cvc, keyboardType: TextInputType.number, obscureText: true, decoration: const InputDecoration(hintText: 'CVC'),
                      validator: (v) => _method != 'card' || RegExp(r'^\d{3,4}$').hasMatch(v ?? '') ? null : '3–4 digits')),
                ]),
              ]),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [const Icon(Icons.info_outline, color: AppColors.warning, size: 18), const SizedBox(width: 8), Expanded(child: Text('Demo checkout: card payments are simulated — nothing is charged.', style: ui(12, color: AppColors.warning, weight: FontWeight.w700)))]),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _busy || s.cart.isEmpty ? null : _pay,
            child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : Text(_method == 'card' ? 'Pay Now' : 'Place Order'),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.lock_outline_rounded, size: 14, color: AppColors.muted), const SizedBox(width: 4), Text('Your payment is secured and encrypted', style: ui(11.5, color: AppColors.muted))]),
        ]),
      ),
    );
  }

  Widget _radio(String label, bool on, VoidCallback onTap, {IconData? icon, Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Panel(
          onTap: onTap, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12), color: on ? AppColors.forest100 : Colors.white,
          child: Row(children: [
            Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 20, color: on ? AppColors.forest : AppColors.muted),
            const SizedBox(width: 10),
            if (icon != null) ...[Icon(icon, size: 18, color: AppColors.ink2), const SizedBox(width: 8)],
            Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: ui(13.5, weight: FontWeight.w700))),
            if (trailing != null) trailing,
          ]),
        ),
      );
}

class OrderSuccessScreen extends StatelessWidget {
  final String orderId;
  const OrderSuccessScreen({super.key, required this.orderId});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(children: [
            const Spacer(),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 900), curve: Curves.elasticOut,
              builder: (_, v, __) => Transform.scale(scale: v, child: Container(width: 110, height: 110, decoration: const BoxDecoration(color: AppColors.forest100, shape: BoxShape.circle), child: const Icon(Icons.check_rounded, size: 60, color: AppColors.forest))),
            ),
            const SizedBox(height: 26),
            FadeSlideIn(index: 3, child: Text('Order confirmed!', style: display(30))),
            const SizedBox(height: 10),
            FadeSlideIn(index: 4, child: Text('Order #${orderId.substring(0, 6).toUpperCase()} is with the store. Follow every step from the Orders tab.', textAlign: TextAlign.center, style: ui(14, color: AppColors.muted, height: 1.5))),
            const Spacer(),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pushReplacement(context, fadeRoute(TrackOrderScreen(orderId: orderId))), child: const Text('Track my order'))),
            const SizedBox(height: 8),
            TextButton(onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst), child: const Text('Continue shopping')),
          ]),
        )),
      );
}
