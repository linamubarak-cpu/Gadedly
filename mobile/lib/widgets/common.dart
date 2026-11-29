import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as dui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';

/// Loads either a bundled asset (assets/...) or a network (https) URL.
class AppImage extends StatelessWidget {
  final String src;
  final BoxFit fit;
  final double? width, height;
  const AppImage(this.src, {super.key, this.fit = BoxFit.cover, this.width, this.height});
  @override
  Widget build(BuildContext context) {
    Widget err(_, __, ___) => Container(color: AppColors.linen, child: const Icon(Icons.image_not_supported_outlined, color: AppColors.muted));
    if (src.startsWith('http')) {
      return Image.network(src, fit: fit, width: width, height: height, errorBuilder: err,
          loadingBuilder: (c, child, p) => p == null ? child : const Shimmer());
    }
    return Image.asset(src, fit: fit, width: width, height: height, errorBuilder: err, frameBuilder: (c, child, frame, sync) {
      if (sync) return child;
      return AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 450), curve: Curves.easeOut, child: child);
    });
  }
}

/// Animated "loom" background: woven threads that drift and glowing shuttles that travel along them.
class LiveThreads extends StatefulWidget {
  final Color base;
  final int count;
  final double opacity;
  const LiveThreads({super.key, this.base = AppColors.forest900, this.count = 22, this.opacity = .38});
  @override
  State<LiveThreads> createState() => _LiveThreadsState();
}

class _LiveThreadsState extends State<LiveThreads> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 40))..repeat();
  late final List<_Thread> _threads;
  @override
  void initState() {
    super.initState();
    final r = math.Random(7);
    const cols = [AppColors.cognac, AppColors.gold, AppColors.cream];
    _threads = List.generate(widget.count, (i) => _Thread(i / (widget.count - 1), 14 + r.nextDouble() * 30, .006 + r.nextDouble() * .01,
        .6 + r.nextDouble() * 1.4, r.nextDouble() * 6.28, cols[i % 3], r.nextDouble() < .2 ? 1.5 : .8, r.nextDouble()));
  }
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    if (reduce) _c.stop();
    return RepaintBoundary(
      child: AnimatedBuilder(animation: _c, builder: (_, __) => CustomPaint(painter: _ThreadPainter(_threads, _c.value * 40, widget.opacity), size: Size.infinite)),
    );
  }
}

class _Thread {
  final double y, amp, freq, speed, phase, w, shuttle;
  final Color color;
  _Thread(this.y, this.amp, this.freq, this.speed, this.phase, this.color, this.w, this.shuttle);
}

class _ThreadPainter extends CustomPainter {
  final List<_Thread> threads;
  final double t, opacity;
  _ThreadPainter(this.threads, this.t, this.opacity);
  double _y(_Thread th, double x, Size s) => s.height * (.06 + th.y * .88) + math.sin(x * th.freq + t * th.speed + th.phase) * th.amp + math.sin(x * .003 + t * .3) * 12;
  @override
  void paint(Canvas canvas, Size size) {
    for (final th in threads) {
      final path = Path();
      for (double x = -8; x <= size.width + 8; x += 10) {
        final y = _y(th, x, size);
        x == -8 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = th.w..color = fade(th.color, opacity * (th.w > 1 ? 1 : .6)));
      final p = ((th.shuttle + t * .025 * th.speed) % 1.2) * size.width;
      final sy = _y(th, p, size);
      canvas.drawCircle(Offset(p, sy), 14, Paint()..shader = dui.Gradient.radial(Offset(p, sy), 14, [fade(th.color, .5), fade(th.color, 0)]));
    }
  }
  @override
  bool shouldRepaint(covariant _ThreadPainter old) => old.t != t;
}

/// Draws a furniture piece upholstered in any fabric image (ImageShader).
class FurniturePreview extends StatefulWidget {
  final String shape, fabricImage;
  const FurniturePreview({super.key, required this.shape, required this.fabricImage});
  @override
  State<FurniturePreview> createState() => _FurniturePreviewState();
}

class _FurniturePreviewState extends State<FurniturePreview> {
  static final Map<String, dui.Image> _cache = {};
  dui.Image? _img;
  @override
  void initState() {
    super.initState();
    _img = _cache[widget.fabricImage];
    if (_img == null) _load();
  }
  @override
  void didUpdateWidget(covariant FurniturePreview old) {
    super.didUpdateWidget(old);
    if (old.fabricImage != widget.fabricImage) {
      _img = _cache[widget.fabricImage];
      if (_img == null) _load();
    }
  }
  Future<void> _load() async {
    final key = widget.fabricImage;
    if (_cache[key] != null) { if (mounted) setState(() => _img = _cache[key]); return; }
    try {
      final data = await rootBundle.load(key);
      final codec = await dui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 256);
      final frame = await codec.getNextFrame();
      _cache[key] = frame.image;
      if (mounted && widget.fabricImage == key) setState(() => _img = frame.image);
    } catch (_) {/* falls back to a flat colour */}
  }
  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 400 / 290,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 380),
          transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .96, end: 1.0).animate(a), child: c)),
          child: SizedBox.expand(key: ValueKey('${widget.shape}${_img.hashCode}'), child: CustomPaint(painter: _FurniturePainter(widget.shape, _img))),
        ),
      );
}

class _FurniturePainter extends CustomPainter {
  final String shape;
  final dui.Image? img;
  _FurniturePainter(this.shape, this.img);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 400;
    canvas.scale(s);
    canvas.drawOval(const Rect.fromLTWH(22, 254, 356, 26), Paint()..shader = dui.Gradient.radial(const Offset(200, 266), 178, [const Color(0x522A1C10), const Color(0x002A1C10)]));
    final fabric = Paint();
    if (img != null) {
      final m = Matrix4.diagonal3Values(120 / img!.width, 120 / img!.height, 1);
      fabric.shader = ImageShader(img!, TileMode.repeated, TileMode.repeated, m.storage);
    } else {
      fabric.color = AppColors.sand;
    }
    final wood = Paint()..shader = dui.Gradient.linear(Offset.zero, const Offset(14, 0), [const Color(0xFF4A2E19), const Color(0xFF8A5A34), const Color(0xFF3E2614)], [0, .5, 1], TileMode.mirror);
    final edge = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = const Color(0x38000000);

    void legs(List<List<double>> l) {
      for (final g in l) {
        final x = g[0], top = g[1], bottom = g[2], w = g.length > 3 ? g[3] : 12.0, splay = g.length > 4 ? g[4] : 0.0;
        canvas.drawPath(Path()..moveTo(x, top)..lineTo(x + w, top)..lineTo(x + w - 3 + splay, bottom)..lineTo(x + 3 + splay, bottom)..close(), wood);
      }
    }
    void part(Path p, {bool side = false, bool dark = false}) {
      canvas.drawPath(p, fabric);
      final b = p.getBounds();
      canvas.drawPath(p, Paint()..shader = side
          ? dui.Gradient.linear(b.centerLeft, b.centerRight, [const Color(0x47000000), const Color(0x1AFFFFFF), const Color(0x38000000)], [0, .5, 1])
          : dui.Gradient.linear(b.topCenter, b.bottomCenter, [const Color(0x42FFFFFF), const Color(0x00FFFFFF), const Color(0x57000000)], [0, .45, 1]));
      if (dark) canvas.drawPath(p, Paint()..color = const Color(0x24000000));
      canvas.drawPath(p, edge);
    }
    Path r(double x, double y, double w, double h, double rad) => Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(rad)));
    void buttons(List<Offset> pts) { for (final o in pts) { canvas.drawCircle(o, 3.2, Paint()..color = const Color(0x59000000)); } }

    switch (shape) {
      case 'sofa':
        legs([[70, 222, 250, 10], [320, 222, 250, 10]]);
        part(r(48, 62, 304, 120, 30)); part(r(86, 82, 112, 80, 20)); part(r(202, 82, 112, 80, 20));
        part(r(48, 176, 304, 52, 12), dark: true); part(r(84, 150, 116, 46, 14)); part(r(200, 150, 116, 46, 14));
        part(r(26, 112, 64, 120, 28), side: true); part(r(310, 112, 64, 120, 28), side: true);
        legs([[48, 226, 262, 13, -4], [339, 226, 262, 13, 4]]);
      case 'loveseat':
        legs([[92, 220, 248, 10], [298, 220, 248, 10]]);
        part(Path()..moveTo(70, 182)..lineTo(70, 102)..quadraticBezierTo(70, 72, 112, 74)..quadraticBezierTo(160, 52, 200, 52)..quadraticBezierTo(240, 52, 288, 74)..quadraticBezierTo(330, 72, 330, 102)..lineTo(330, 182)..close());
        part(r(70, 176, 260, 52, 12), dark: true); part(r(100, 150, 100, 44, 14)); part(r(200, 150, 100, 44, 14));
        part(r(50, 116, 58, 114, 26), side: true); part(r(292, 116, 58, 114, 26), side: true);
        legs([[62, 226, 262, 12, -4], [326, 226, 262, 12, 4]]);
      case 'wingback':
        legs([[150, 226, 250, 10], [240, 226, 250, 10]]);
        part(Path()..moveTo(140, 204)..lineTo(140, 80)..quadraticBezierTo(140, 30, 200, 28)..quadraticBezierTo(260, 30, 260, 80)..lineTo(260, 204)..close());
        part(Path()..moveTo(142, 92)..quadraticBezierTo(110, 84, 108, 122)..lineTo(110, 176)..lineTo(150, 176)..close(), side: true);
        part(Path()..moveTo(258, 92)..quadraticBezierTo(290, 84, 292, 122)..lineTo(290, 176)..lineTo(250, 176)..close(), side: true);
        part(r(118, 194, 164, 40, 10), dark: true); part(r(140, 166, 120, 40, 14));
        part(r(102, 148, 52, 86, 22), side: true); part(r(246, 148, 52, 86, 22), side: true);
        legs([[112, 232, 262, 14, -2], [274, 232, 262, 14, 2]]);
      case 'chaise':
        legs([[78, 220, 256, 11, -3], [326, 220, 256, 11, 3], [200, 220, 250, 10]]);
        part(r(60, 176, 300, 48, 12), dark: true); part(r(96, 148, 252, 42, 16));
        part(Path()..moveTo(52, 224)..lineTo(52, 110)..quadraticBezierTo(52, 58, 92, 62)..quadraticBezierTo(124, 66, 118, 100)..quadraticBezierTo(114, 122, 98, 132)..lineTo(102, 224)..close(), side: true);
        part(r(98, 126, 54, 32, 16));
      case 'ottoman':
        canvas.drawPath(r(122, 222, 20, 30, 6), wood); canvas.drawPath(r(258, 222, 20, 30, 6), wood);
        part(r(112, 132, 176, 96, 18), dark: true); part(r(104, 108, 192, 44, 18));
        buttons(const [Offset(150, 130), Offset(200, 130), Offset(250, 130)]);
      case 'bench':
        legs([[84, 186, 254, 12, -4], [304, 186, 254, 12, 4], [120, 186, 240, 10], [270, 186, 240, 10]]);
        canvas.drawPath(r(70, 176, 260, 16, 4), wood); part(r(62, 134, 276, 48, 16));
        buttons(const [Offset(100, 156), Offset(150, 156), Offset(200, 156), Offset(250, 156), Offset(300, 156)]);
      case 'headboard':
        final arch = Path()..moveTo(88, 252)..lineTo(88, 118)..quadraticBezierTo(88, 36, 200, 36)..quadraticBezierTo(312, 36, 312, 118)..lineTo(312, 252)..close();
        part(arch);
        canvas.save(); canvas.clipPath(arch);
        for (final x in [124.0, 162.0, 200.0, 238.0, 276.0]) { canvas.drawLine(Offset(x, 30), Offset(x, 260), Paint()..color = const Color(0x38000000)..strokeWidth = 3); }
        canvas.restore();
        canvas.drawPath(r(66, 204, 268, 50, 10), Paint()..color = const Color(0xFFF5F0E6));
        canvas.drawPath(r(98, 178, 92, 38, 16), Paint()..color = const Color(0xFFFFFDF8)); canvas.drawPath(r(210, 178, 92, 38, 16), Paint()..color = const Color(0xFFFFFDF8));
      case 'dining':
        canvas.drawPath(r(152, 150, 10, 104, 4), wood); canvas.drawPath(r(238, 150, 10, 104, 4), wood);
        part(r(146, 36, 108, 128, 34)); part(r(128, 164, 144, 36, 12));
        legs([[134, 196, 266, 11, -3], [255, 196, 266, 11, 3]]);
      default: // armchair
        legs([[140, 220, 248, 10], [250, 220, 248, 10]]);
        part(r(118, 44, 164, 152, 42)); part(r(108, 186, 184, 46, 12), dark: true); part(r(136, 158, 128, 42, 14));
        part(r(90, 112, 60, 120, 26), side: true); part(r(250, 112, 60, 120, 26), side: true);
        legs([[104, 228, 266, 13, -6], [283, 228, 266, 13, 6]]);
    }
  }

  @override
  bool shouldRepaint(covariant _FurniturePainter old) => old.shape != shape || old.img != img;
}

/// Staggered fade + slide entrance.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;
  final Offset offset;
  const FadeSlideIn({super.key, required this.child, this.index = 0, this.offset = const Offset(0, 24)});
  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer(Duration(milliseconds: 60 * math.min(widget.index, 10)), () { if (mounted) _c.forward(); });
  }
  @override
  void dispose() { _t?.cancel(); _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    final a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return AnimatedBuilder(animation: a, child: widget.child, builder: (_, child) => Opacity(opacity: a.value, child: Transform.translate(offset: widget.offset * (1 - a.value), child: child)));
  }
}

/// Scale-down press feedback for any tappable.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const Pressable({super.key, required this.child, this.onTap});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap == null ? null : () { HapticFeedback.selectionClick(); widget.onTap!(); },
        child: AnimatedScale(scale: _down ? .97 : 1, duration: const Duration(milliseconds: 140), child: widget.child),
      );
}

class Shimmer extends StatefulWidget {
  final double? height, width;
  final double radius;
  const Shimmer({super.key, this.height, this.width, this.radius = 16});
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Container(
          height: widget.height, width: widget.width,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(begin: Alignment(-1 + _c.value * 3 - 1, 0), end: Alignment(_c.value * 3 - 1, 0), colors: const [AppColors.linen, Colors.white, AppColors.linen]),
          ),
        ),
      );
}

/// Heart that pops when toggled.
class FavButton extends StatefulWidget {
  final String productId;
  final double size;
  final bool filledBg;
  const FavButton({super.key, required this.productId, this.size = 40, this.filledBg = true});
  @override
  State<FavButton> createState() => _FavButtonState();
}

class _FavButtonState extends State<FavButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    final on = session.isFavorite(widget.productId);
    final scale = TweenSequence([TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.4), weight: 35), TweenSequenceItem(tween: Tween(begin: 1.4, end: .9), weight: 30), TweenSequenceItem(tween: Tween(begin: .9, end: 1.0), weight: 35)]).animate(CurvedAnimation(parent: _c, curve: Curves.easeOut));
    return Semantics(
      button: true, label: on ? 'Remove from favourites' : 'Save to favourites',
      child: GestureDetector(
        onTap: () async {
          HapticFeedback.lightImpact();
          if (!on) _c.forward(from: 0);
          try { await session.toggleFavorite(widget.productId); } catch (e) { if (context.mounted) showSnack(context, 'Could not update favourites. Check your connection.', error: true); }
        },
        child: Container(
          width: widget.size, height: widget.size,
          decoration: widget.filledBg ? BoxDecoration(color: fade(Colors.white, .94), shape: BoxShape.circle, boxShadow: AppShadows.soft) : null,
          child: ScaleTransition(scale: scale, child: Icon(on ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: on ? const Color(0xFFC2413B) : AppColors.ink, size: widget.size * .52)),
        ),
      ),
    );
  }
}

class Stars extends StatelessWidget {
  final double rating;
  final double size;
  final Color? color;
  const Stars(this.rating, {super.key, this.size = 14, this.color});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.star_rounded, size: size + 2, color: const Color(0xFFD19A2A)),
        const SizedBox(width: 3),
        Text(rating.toStringAsFixed(1), style: TextStyle(fontWeight: FontWeight.w800, fontSize: size, color: color ?? AppColors.ink)),
      ]);
}

class Chip2 extends StatelessWidget {
  final String label;
  final Color bg, fg;
  const Chip2(this.label, {super.key, this.bg = AppColors.linen, this.fg = AppColors.ink2});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
      );
}

class SectionHeader extends StatelessWidget {
  final String eyebrow, title;
  final String? action;
  final VoidCallback? onAction;
  const SectionHeader({super.key, required this.eyebrow, required this.title, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 12, 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(eyebrow.toUpperCase(), style: eyebrowStyle()),
            const SizedBox(height: 6),
            Text(title, style: display(25)),
          ])),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.forest700))),
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, text;
  final String? action;
  final VoidCallback? onAction;
  const EmptyState({super.key, required this.icon, required this.title, required this.text, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _Bob(child: Container(width: 112, height: 112, decoration: BoxDecoration(color: AppColors.linen, borderRadius: BorderRadius.circular(36)), child: Icon(icon, size: 48, color: AppColors.cognac600))),
            const SizedBox(height: 22),
            Text(title, style: display(24), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, height: 1.5)),
            if (action != null) ...[const SizedBox(height: 22), FilledButton(onPressed: onAction, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Text(action!)))],
          ]),
        ),
      );
}

class _Bob extends StatefulWidget {
  final Widget child;
  const _Bob({required this.child});
  @override
  State<_Bob> createState() => _BobState();
}

class _BobState extends State<_Bob> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat(reverse: true);
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _c, child: widget.child, builder: (_, c) => Transform.translate(offset: Offset(0, -8 * Curves.easeInOut.transform(_c.value)), child: c));
}

class QtyStepper extends StatelessWidget {
  final double value, step, min;
  final ValueChanged<double> onChanged;
  final String unit;
  const QtyStepper({super.key, required this.value, required this.onChanged, this.step = 1, this.min = 1, this.unit = ''});
  @override
  Widget build(BuildContext context) {
    final label = value % 1 == 0 ? value.toInt().toString() : value.toString();
    Widget b(IconData i, VoidCallback? f, String sem) => Semantics(button: true, label: sem, child: InkResponse(onTap: f, radius: 22, child: Padding(padding: const EdgeInsets.all(9), child: Icon(i, size: 18, color: f == null ? AppColors.muted : AppColors.forest))));
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: fade(AppColors.ink, .14), width: 1.4)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        b(Icons.remove_rounded, value - step >= min ? () => onChanged(value - step) : null, 'Decrease'),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: SizedBox(key: ValueKey(value), width: unit.isEmpty ? 30 : 46, child: Text('$label$unit', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
        ),
        b(Icons.add_rounded, () => onChanged(value + step), 'Increase'),
      ]),
    );
  }
}

void showSnack(BuildContext context, String msg, {bool error = false, String? action, VoidCallback? onAction}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      backgroundColor: error ? const Color(0xFF5A1F1F) : AppColors.forest900,
      content: Row(children: [Icon(error ? Icons.error_outline : Icons.check_circle_outline, color: error ? const Color(0xFFFFB3AB) : const Color(0xFF7BD3A4)), const SizedBox(width: 12), Expanded(child: Text(msg))]),
      action: action == null ? null : SnackBarAction(label: action, textColor: AppColors.cognac, onPressed: onAction ?? () {}),
    ));
}

/// Fade + slide route used across the app.
Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 480),
      reverseTransitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(opacity: c, child: SlideTransition(position: Tween(begin: const Offset(0, .04), end: Offset.zero).animate(c), child: child));
      },
    );
