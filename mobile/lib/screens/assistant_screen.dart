import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'craftsmen_screen.dart';
import 'designers_screen.dart';
import 'product_screen.dart';

/// Mockup 6 — Furniture Assistant.
/// A guided, rule-based assistant (no external AI service): it asks a few questions,
/// then recommends services, fabrics from the live catalogue, a craftsman and a cost estimate.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _Msg {
  final bool bot;
  final String text;
  final List<String> replies;
  final List<Product> fabrics;
  final Person? craftsman;
  final bool designerCta;
  const _Msg(this.bot, this.text, {this.replies = const [], this.fabrics = const [], this.craftsman, this.designerCta = false});
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [];
  bool _typing = false;

  // answers collected so far
  String? _piece, _goal, _style, _budget;

  static const _pieces = {'Sofa': (11.0, 5500), 'Armchair': (5.0, 2800), 'Dining chair': (1.5, 800), 'Loveseat': (8.0, 4600), 'Headboard': (3.5, 2000), 'Ottoman': (2.5, 1400)};
  static const _goals = ['Reupholster', 'Repair / foam', 'Restyle completely', 'Just choose fabric'];
  static const _styles = ['Modern', 'Classic', 'Minimal', 'Bold'];
  static const _budgets = ['Under EGP 550/m', 'EGP 550–800/m', 'Premium'];

  @override
  void initState() {
    super.initState();
    _restart(silent: true);
  }

  @override
  void dispose() { _input.dispose(); _scroll.dispose(); super.dispose(); }

  void _restart({bool silent = false}) {
    _piece = _goal = _style = _budget = null;
    _msgs
      ..clear()
      ..add(const _Msg(true, 'Hi! I’m your furniture assistant. Tell me what you’d like to renovate, repair or customise.', replies: ['Sofa', 'Armchair', 'Dining chair', 'Loveseat', 'Headboard', 'Ottoman']));
    if (!silent) setState(() {});
  }

  Future<void> _bot(_Msg m) async {
    setState(() => _typing = true);
    _toBottom();
    await Future.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    setState(() { _typing = false; _msgs.add(m); });
    _toBottom();
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent + 200, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      });

  /// Understands short free-text answers with simple keyword rules.
  String? _match(String text, Iterable<String> options, Map<String, String> synonyms) {
    final t = text.toLowerCase();
    for (final o in options) { if (t.contains(o.toLowerCase())) return o; }
    for (final e in synonyms.entries) { if (t.contains(e.key)) return e.value; }
    return null;
  }

  Future<void> _send(String text) async {
    text = text.trim();
    if (text.isEmpty || _typing) return;
    _input.clear();
    setState(() => _msgs.add(_Msg(false, text)));
    _toBottom();

    if (text.toLowerCase().contains('start over') || text.toLowerCase() == 'restart') { _restart(); return; }

    if (_piece == null) {
      _piece = _match(text, _pieces.keys, {'couch': 'Sofa', 'kanaba': 'Sofa', 'chair': 'Armchair', 'fotey': 'Armchair', 'bed': 'Headboard', 'pouf': 'Ottoman', 'stool': 'Ottoman', 'salon': 'Sofa'});
      if (_piece == null) return _bot(const _Msg(true, 'I can help with sofas, armchairs, dining chairs, loveseats, headboards and ottomans. Which one is it?', replies: ['Sofa', 'Armchair', 'Dining chair', 'Headboard']));
      return _bot(_Msg(true, 'Great — a ${_piece!.toLowerCase()}. What would you like to do with it?', replies: _goals));
    }
    if (_goal == null) {
      _goal = _match(text, _goals, {'fabric': 'Reupholster', 'cover': 'Reupholster', 'upholst': 'Reupholster', 'torn': 'Reupholster', 'broken': 'Repair / foam', 'repair': 'Repair / foam',
        'foam': 'Repair / foam', 'sag': 'Repair / foam', 'leg': 'Repair / foam', 'fix': 'Repair / foam', 'redesign': 'Restyle completely', 'style': 'Restyle completely', 'new look': 'Restyle completely', 'choose': 'Just choose fabric'});
      if (_goal == null) return _bot(const _Msg(true, 'Is it about new fabric, fixing damage (springs, foam, legs) or a complete restyle?', replies: _goals));
      return _bot(_Msg(true, _goal == 'Repair / foam' ? 'Got it. Repairs often go well with fresh fabric. What style do you like?' : 'Great! What style are you looking for?', replies: _styles));
    }
    if (_style == null) {
      _style = _match(text, _styles, {'contemporary': 'Modern', 'simple': 'Minimal', 'clean': 'Minimal', 'vintage': 'Classic', 'traditional': 'Classic', 'royal': 'Classic', 'colorful': 'Bold', 'colourful': 'Bold', 'statement': 'Bold'});
      if (_style == null) return _bot(const _Msg(true, 'Pick the closest style — modern, classic, minimal or bold.', replies: _styles));
      return _bot(const _Msg(true, 'And what fabric budget per meter feels right?', replies: _budgets));
    }
    if (_budget == null) {
      _budget = _match(text, _budgets, {'cheap': 'Under EGP 550/m', 'low': 'Under EGP 550/m', 'under': 'Under EGP 550/m', 'mid': 'EGP 550–800/m', 'medium': 'EGP 550–800/m', 'luxury': 'Premium', 'high': 'Premium', 'any': 'Premium'}) ?? 'EGP 550–800/m';
      return _recommend();
    }
    // after recommendations: free questions
    final t = text.toLowerCase();
    if (t.contains('craft')) return _bot(const _Msg(true, 'You can compare all craftsmen — price, rating and turnaround — on the craftsman screen.', replies: ['Start over']));
    if (t.contains('design')) return _bot(const _Msg(true, 'A designer can plan the whole room with you. Consultations are paid and booked separately.', designerCta: true, replies: ['Start over']));
    return _bot(const _Msg(true, 'Tap a fabric to see it on furniture, or say “start over” to plan another piece.', replies: ['Start over']));
  }

  Future<void> _recommend() async {
    final cat = context.read<CatalogProvider>();
    final (meters, labour) = _pieces[_piece]!;
    final cats = switch (_style) { 'Classic' => ['Jacquard', 'Velvet'], 'Minimal' => ['Weave', 'Satin'], 'Bold' => ['Velvet', 'Jacquard', 'Stripe'], _ => ['Weave', 'Satin', 'Stripe'] };
    final (lo, hi) = switch (_budget) { 'Under EGP 550/m' => (0.0, 550.0), 'Premium' => (750.0, 99999.0), _ => (550.0, 800.0) };
    var picks = cat.fabrics.where((f) => cats.contains(f.category) && f.price >= lo && f.price <= hi).toList()..sort((a, b) => b.rating.compareTo(a.rating));
    if (picks.length < 3) picks = (cat.fabrics.where((f) => cats.contains(f.category)).toList()..sort((a, b) => (a.price - (lo + hi.clamp(0, 1200)) / 2).abs().compareTo((b.price - (lo + hi.clamp(0, 1200)) / 2).abs())));
    picks = picks.take(3).toList();
    final repair = _goal == 'Repair / foam';
    final craftsmanId = repair ? 'p2' : _goal == 'Just choose fabric' ? 'p4' : 'p1';
    final craftsman = cat.people.where((p) => p.id == craftsmanId).firstOrNull ?? cat.people.firstOrNull;
    final minF = picks.isEmpty ? 0.0 : picks.map((f) => f.price).reduce((a, b) => a < b ? a : b);
    final maxF = picks.isEmpty ? 0.0 : picks.map((f) => f.price).reduce((a, b) => a > b ? a : b);
    final labourNow = repair ? (labour * 1.3).round() : labour;
    final services = <String>[
      if (_goal != 'Just choose fabric') 'Reupholstery',
      if (repair) 'Foam & spring replacement',
      if (repair) 'Frame repair',
      if (_goal == 'Restyle completely') 'Design consultation',
    ];
    final summary = StringBuffer()
      ..writeln('Here’s your plan for the ${_piece!.toLowerCase()}:')
      ..writeln()
      ..writeln('• Fabric needed: about ${meters % 1 == 0 ? meters.toInt() : meters} m')
      ..writeln(services.isEmpty ? '• Service: fabric purchase only' : '• Services: ${services.join(', ')}');
    if (picks.isNotEmpty) {
      final low = meters * minF + (_goal == 'Just choose fabric' ? 0 : labourNow);
      final high = meters * maxF + (_goal == 'Just choose fabric' ? 0 : labourNow);
      summary.writeln('• Estimated total: ${egp(low)} – ${egp(high)}');
    }
    summary.write('\nThese $_style fabrics fit your budget:');
    await _bot(_Msg(true, summary.toString(), fabrics: picks));
    await _bot(_Msg(true, repair ? 'For repairs I recommend this craftsman — restoration is his speciality:' : 'This craftsman is a great match for the job:', craftsman: craftsman, designerCta: _goal == 'Restyle completely', replies: const ['Start over']));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Row(children: [
            const IconTile(Icons.smart_toy_outlined, size: 32),
            const SizedBox(width: 10),
            Text('Furniture Assistant', style: ui(17, weight: FontWeight.w800)),
          ]),
          actions: [
            IconButton(tooltip: 'Start over', icon: const Icon(Icons.refresh_rounded), onPressed: _restart),
            IconButton(tooltip: 'About the assistant', icon: const Icon(Icons.info_outline_rounded), onPressed: () => showDialog(context: context, builder: (c) => AlertDialog(
              title: const Text('Guided assistant'),
              content: const Text('This free assistant uses a set of questions and renovation rules to suggest services, fabrics from our stores, a craftsman and a cost estimate. It is not an AI chatbot. For expert advice, book an interior designer.'),
              actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Got it'))],
            ))),
          ],
        ),
        body: Column(children: [
          Expanded(child: ListView.builder(
            controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            itemCount: _msgs.length + (_typing ? 1 : 0),
            itemBuilder: (_, i) {
              if (i == _msgs.length) return const _Typing();
              final m = _msgs[i];
              final isLast = i == _msgs.length - 1;
              return FadeSlideIn(key: ValueKey(i), offset: Offset(m.bot ? -16 : 16, 0), child: _bubble(m, isLast));
            },
          )),
          Container(
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
            padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
            child: SafeArea(top: false, child: Row(children: [
              Expanded(child: TextField(
                controller: _input, onSubmitted: _send, textInputAction: TextInputAction.send, style: ui(14),
                decoration: InputDecoration(hintText: 'Type your message...', filled: true, fillColor: AppColors.bg,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: AppColors.forest500))),
              )),
              const SizedBox(width: 8),
              Material(color: AppColors.forest, shape: const CircleBorder(), child: InkWell(
                customBorder: const CircleBorder(), onTap: () => _send(_input.text),
                child: const SizedBox(width: 44, height: 44, child: Icon(Icons.send_rounded, color: Colors.white, size: 20, semanticLabel: 'Send')),
              )),
            ])),
          ),
        ]),
      );

  Widget _bubble(_Msg m, bool isLast) {
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .76),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: m.bot ? Colors.white : AppColors.forest,
        border: m.bot ? Border.all(color: AppColors.border) : null,
        borderRadius: BorderRadius.only(topLeft: const Radius.circular(16), topRight: const Radius.circular(16), bottomLeft: Radius.circular(m.bot ? 4 : 16), bottomRight: Radius.circular(m.bot ? 16 : 4)),
      ),
      child: Text(m.text, style: ui(13.5, color: m.bot ? AppColors.ink : Colors.white, height: 1.45)),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: m.bot ? CrossAxisAlignment.start : CrossAxisAlignment.end, children: [
        Row(mainAxisAlignment: m.bot ? MainAxisAlignment.start : MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (m.bot) ...[const IconTile(Icons.smart_toy_outlined, size: 28), const SizedBox(width: 8)],
          Flexible(child: bubble),
        ]),
        if (m.fabrics.isNotEmpty) Padding(
          padding: const EdgeInsets.only(left: 36, top: 8),
          child: SizedBox(height: 150, child: ListView.separated(
            scrollDirection: Axis.horizontal, itemCount: m.fabrics.length, separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final f = m.fabrics[i];
              return Pressable(onTap: () => Navigator.push(context, fadeRoute(ProductScreen(productId: f.id))), child: Container(
                width: 124, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)), clipBehavior: Clip.antiAlias,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: AppImage(f.image, width: 124)),
                  Padding(padding: const EdgeInsets.all(8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(11.5, weight: FontWeight.w800)),
                    Text('${egp(f.price)}/m', style: ui(11, color: AppColors.forest, weight: FontWeight.w700)),
                  ])),
                ]),
              ));
            },
          )),
        ),
        if (m.craftsman != null) Padding(
          padding: const EdgeInsets.only(left: 36, top: 8),
          child: Panel(padding: const EdgeInsets.all(10), child: Row(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(borderRadius: BorderRadius.circular(10), child: AppImage(m.craftsman!.photo, width: 48, height: 48)),
            const SizedBox(width: 10),
            Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.craftsman!.name, style: ui(13.5, weight: FontWeight.w800)),
              Text(m.craftsman!.role, style: ui(11.5, color: AppColors.muted)),
              RatingLine(m.craftsman!.rating, count: m.craftsman!.jobs, size: 11),
            ])),
            const SizedBox(width: 8),
            FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 12)),
                onPressed: () => Navigator.push(context, fadeRoute(const CraftsmenScreen())), child: Text('Book', style: ui(12.5, weight: FontWeight.w800, color: Colors.white))),
          ])),
        ),
        if (m.designerCta) Padding(
          padding: const EdgeInsets.only(left: 36, top: 8),
          child: OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)), onPressed: () => Navigator.push(context, fadeRoute(const DesignersScreen())),
              icon: const Icon(Icons.design_services_outlined, size: 18), label: const Text('Talk to an interior designer (paid)')),
        ),
        if (isLast && m.replies.isNotEmpty && !_typing) Padding(
          padding: const EdgeInsets.only(left: 36, top: 10),
          child: Wrap(spacing: 8, runSpacing: 8, children: m.replies.map((r) => ActionChip(
            label: Text(r), onPressed: () => _send(r), backgroundColor: Colors.white,
            labelStyle: ui(12.5, weight: FontWeight.w700, color: AppColors.ink2), shape: StadiumBorder(side: const BorderSide(color: AppColors.border)),
          )).toList()),
        ),
      ]),
    );
  }
}

class _Typing extends StatefulWidget {
  const _Typing();
  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          const IconTile(Icons.smart_toy_outlined, size: 28),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(16)),
            child: AnimatedBuilder(animation: _c, builder: (_, __) => Row(children: List.generate(3, (i) {
              final t = ((_c.value * 3 - i) % 3).clamp(0.0, 1.0);
              return Container(margin: const EdgeInsets.symmetric(horizontal: 2), width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: fade(AppColors.muted, .35 + .65 * (1 - (t - .5).abs() * 2).clamp(0.0, 1.0))));
            }))),
          ),
        ]),
      );
}
