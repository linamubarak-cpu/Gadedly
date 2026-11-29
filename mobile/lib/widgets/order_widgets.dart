import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'ui.dart';

Widget statusChip(AppOrder o) {
  if (o.cancelled) return const Chip2('Cancelled', bg: AppColors.errorBg, fg: AppColors.error);
  if (o.delivered) return const Chip2('Delivered', bg: AppColors.successBg, fg: AppColors.success);
  return Chip2(o.statusLabel, bg: o.status == 0 ? AppColors.warningBg : AppColors.infoBg, fg: o.status == 0 ? AppColors.warning : AppColors.info);
}

Widget bookingChip(String status) => switch (status) {
      'Accepted' => const Chip2('Accepted', bg: AppColors.infoBg, fg: AppColors.info),
      'Completed' => const Chip2('Completed', bg: AppColors.successBg, fg: AppColors.success),
      'Declined' || 'Cancelled' => Chip2(status, bg: AppColors.errorBg, fg: AppColors.error),
      _ => const Chip2('Requested', bg: AppColors.warningBg, fg: AppColors.warning),
    };

/// Vertical tracking timeline (fixed-height rows — no intrinsic layout, works everywhere).
class OrderTimeline extends StatelessWidget {
  final AppOrder order;
  const OrderTimeline(this.order, {super.key});

  @override
  Widget build(BuildContext context) {
    final o = order;
    final reached = o.cancelled ? (o.history.length - 1).clamp(0, OrderStatus.last) : o.status.clamp(0, OrderStatus.last);
    final rows = <Widget>[];
    for (var i = 0; i <= OrderStatus.last; i++) {
      // 2 done · 1 current · 0 upcoming
      final state = i < reached || (i == reached && (o.delivered || o.cancelled)) ? 2 : i == reached ? 1 : 0;
      final when = i < o.history.length
          ? shortDate(o.history[i])
          : (i == OrderStatus.last && !o.cancelled ? 'Expected ${shortDate(o.createdAt.add(const Duration(days: 7)), time: false)}' : null);
      rows.add(_row(i, OrderStatus.steps[i], state, when, showLine: i < OrderStatus.last || o.cancelled, lineDone: i < reached));
    }
    if (o.cancelled) rows.add(_row(99, o.cancelledBy == Roles.customer ? 'Cancelled by you' : 'Cancelled by the store', 3, null, showLine: false, lineDone: false));
    return Column(children: rows);
  }

  Widget _row(int i, String label, int state, String? when, {required bool showLine, required bool lineDone}) {
    final color = switch (state) { 2 || 1 => AppColors.forest, 3 => AppColors.error, _ => AppColors.border };
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: 24,
        child: Column(children: [
          Container(
            width: 18, height: 18, margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(shape: BoxShape.circle, color: state == 1 ? Colors.white : (state == 0 ? Colors.white : color), border: Border.all(color: color, width: state == 1 ? 5 : 2)),
            child: state == 2 ? const Icon(Icons.check_rounded, size: 11, color: Colors.white) : state == 3 ? const Icon(Icons.close_rounded, size: 11, color: Colors.white) : null,
          ),
          if (showLine)
            SizedBox(
              height: 30, width: 2,
              child: Stack(children: [
                Container(color: AppColors.border),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: lineDone ? 1 : 0), duration: Duration(milliseconds: 350 + (i % 10) * 110), curve: Curves.easeOutCubic,
                  builder: (_, v, __) => Align(alignment: Alignment.topCenter, child: Container(width: 2, height: 30 * v, color: AppColors.forest)),
                ),
              ]),
            ),
        ]),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: ui(14, weight: state == 0 ? FontWeight.w600 : FontWeight.w800, color: state == 0 ? AppColors.muted : state == 3 ? AppColors.error : AppColors.forest)),
        if (when != null) Text(when, style: ui(11.5, color: AppColors.muted)),
      ])),
    ]);
  }
}

/// Stylised route map (no map SDK or API key needed).
class RouteMap extends StatelessWidget {
  final double progress;
  const RouteMap({super.key, required this.progress});
  @override
  Widget build(BuildContext context) => Container(
        height: 140,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.lg), border: Border.all(color: AppColors.border)),
        clipBehavior: Clip.antiAlias,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)), duration: const Duration(milliseconds: 900), curve: Curves.easeOutCubic,
          builder: (_, v, __) => CustomPaint(painter: _MapPainter(v), child: const SizedBox.expand()),
        ),
      );
}

class _MapPainter extends CustomPainter {
  final double progress;
  _MapPainter(this.progress);
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFF1EEE6));
    final block = Paint()..color = const Color(0xFFE6E1D5);
    for (var x = 0.0; x < size.width; x += 46) {
      for (var y = 0.0; y < size.height; y += 38) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + 6, y + 6, 34, 26), const Radius.circular(4)), block);
      }
    }
    canvas.drawRect(Rect.fromLTWH(0, size.height * .55, size.width, 10), Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromLTWH(size.width * .62, 0, 10, size.height), Paint()..color = Colors.white);
    final a = Offset(size.width * .15, size.height * .72), b = Offset(size.width * .85, size.height * .25);
    final mid = size.width * .5;
    final pts = [a, Offset(mid, a.dy), Offset(mid, b.dy), b];
    final route = Path()..moveTo(a.dx, a.dy);
    for (final p in pts.skip(1)) { route.lineTo(p.dx, p.dy); }
    canvas.drawPath(route, Paint()..color = fade(AppColors.forest, .25)..style = PaintingStyle.stroke..strokeWidth = 4..strokeCap = StrokeCap.round);
    // progress along the polyline, computed manually (avoids PathMetrics differences between platforms)
    final segs = <double>[];
    for (var i = 0; i < pts.length - 1; i++) { segs.add((pts[i + 1] - pts[i]).distance); }
    final total = segs.fold(0.0, (s, e) => s + e);
    var remaining = total * progress;
    final done = Path()..moveTo(a.dx, a.dy);
    var pos = a;
    for (var i = 0; i < segs.length && remaining > 0; i++) {
      final t = (remaining / segs[i]).clamp(0.0, 1.0);
      pos = Offset.lerp(pts[i], pts[i + 1], t)!;
      done.lineTo(pos.dx, pos.dy);
      remaining -= segs[i];
    }
    canvas.drawPath(done, Paint()..color = AppColors.forest..style = PaintingStyle.stroke..strokeWidth = 4..strokeCap = StrokeCap.round);
    void pin(Offset o, Color c) { canvas.drawCircle(o, 10, Paint()..color = fade(c, .2)); canvas.drawCircle(o, 6, Paint()..color = c); }
    pin(a, AppColors.muted);
    pin(b, AppColors.forest);
    if (progress > 0 && progress < 1) {
      canvas.drawCircle(pos, 9, Paint()..color = Colors.white);
      canvas.drawCircle(pos, 6, Paint()..color = AppColors.cognac);
    }
  }
  @override
  bool shouldRepaint(covariant _MapPainter old) => old.progress != progress;
}

/// Items + totals card. With [storeId], shows only that store's lines.
class OrderItemsPanel extends StatelessWidget {
  final AppOrder order;
  final String? storeId;
  const OrderItemsPanel(this.order, {super.key, this.storeId});
  @override
  Widget build(BuildContext context) {
    final items = storeId == null ? order.items : order.items.where((i) => i.storeId == storeId).toList();
    return Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Items', style: ui(14, weight: FontWeight.w800)),
      const SizedBox(height: 8),
      for (final i in items) Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(8), child: AppImage(i.image, width: 42, height: 42)),
        const SizedBox(width: 10),
        Expanded(child: Text('${i.name} · ${qtyLabel(i.qty, i.isFabric)}', style: ui(12.5, weight: FontWeight.w600))),
        Text(egp(i.total), style: ui(12.5, weight: FontWeight.w800)),
      ])),
      const Divider(),
      if (storeId == null) ...[
        KeyValue('Subtotal', egp(order.subtotal)), KeyValue('Delivery fee', egp(order.delivery)), KeyValue('Platform fee', egp(order.platformFee)),
        KeyValue('Total', egp(order.total), bold: true),
      ] else
        KeyValue('Your items', egp(order.storeTotal(storeId!)), bold: true),
      const SizedBox(height: 6),
      Text('${order.payment == 'card' ? 'Card (simulated)' : 'Cash on delivery'} · ${order.phone}', style: ui(12, color: AppColors.muted)),
      Text(order.address, style: ui(12, color: AppColors.muted)),
      if (order.notes.isNotEmpty) Text('Note: ${order.notes}', style: ui(12, color: AppColors.ink2)),
    ]));
  }
}

/// Message thread stored on an order or booking document.
class ChatThread extends StatefulWidget {
  final List<ChatMessage> messages;
  final String me; // 'customer' or 'provider'
  final Future<void> Function(String text) onSend;
  final String emptyText;
  const ChatThread({super.key, required this.messages, required this.me, required this.onSend, this.emptyText = 'No messages yet.'});
  @override
  State<ChatThread> createState() => _ChatThreadState();
}

class _ChatThreadState extends State<ChatThread> {
  final _c = TextEditingController();
  bool _sending = false;
  @override
  void dispose() { _c.dispose(); super.dispose(); }

  Future<void> _send() async {
    final t = _c.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.onSend(t);
      _c.clear();
    } catch (e) {
      if (mounted) showSnack(context, 'Message not sent. Check your connection.', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Messages', style: ui(14, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (widget.messages.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(widget.emptyText, style: ui(12.5, color: AppColors.muted))),
        for (final m in widget.messages) Align(
          alignment: m.from == widget.me ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(bottom: 6), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            constraints: const BoxConstraints(maxWidth: 260),
            decoration: BoxDecoration(color: m.from == widget.me ? AppColors.forest : AppColors.linen, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (m.from != widget.me) Text(m.name, style: ui(10.5, weight: FontWeight.w800, color: AppColors.forest)),
              Text(m.text, style: ui(13, color: m.from == widget.me ? Colors.white : AppColors.ink)),
              Text(shortDate(m.at), style: ui(9.5, color: m.from == widget.me ? Colors.white70 : AppColors.muted)),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: TextField(controller: _c, onSubmitted: (_) => _send(), textInputAction: TextInputAction.send, style: ui(13.5), decoration: const InputDecoration(hintText: 'Write a message…'))),
          const SizedBox(width: 8),
          Material(color: AppColors.forest, shape: const CircleBorder(), child: InkWell(
            customBorder: const CircleBorder(), onTap: _send,
            child: SizedBox(width: 44, height: 44, child: _sending ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded, color: Colors.white, size: 19, semanticLabel: 'Send')),
          )),
        ]),
      ]));
}

/// Wraps a Firestore document stream with loading / error / missing states, and catches parse errors
/// so a bad document shows a message instead of a red screen.
class DocView<T> extends StatelessWidget {
  final Stream<dynamic> stream;
  final T Function(dynamic snapshot) parse;
  final Widget Function(BuildContext, T) builder;
  final String title;
  const DocView({super.key, required this.stream, required this.parse, required this.builder, required this.title});
  @override
  Widget build(BuildContext context) => StreamBuilder<dynamic>(
        stream: stream,
        builder: (context, snap) {
          Widget wrap(Widget body) => Scaffold(appBar: simpleBar(context, title), body: body);
          if (snap.hasError) return wrap(EmptyState(icon: Icons.cloud_off_rounded, title: 'Couldn’t load this', text: '${snap.error}'.contains('permission') ? 'Permission denied — publish the latest firestore.rules in the Firebase console.' : '${snap.error}'));
          if (!snap.hasData) return wrap(const Center(child: CircularProgressIndicator()));
          if (snap.data.exists != true) return wrap(const EmptyState(icon: Icons.search_off_rounded, title: 'Not found', text: 'It may have been removed.'));
          T value;
          try {
            value = parse(snap.data);
          } catch (e) {
            return wrap(EmptyState(icon: Icons.error_outline_rounded, title: 'This record looks damaged', text: '$e'));
          }
          return builder(context, value);
        },
      );
}
