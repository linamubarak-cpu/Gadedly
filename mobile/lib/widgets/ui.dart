import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// White rounded card with the soft border used across the mockups.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final Color color;
  final VoidCallback? onTap;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.margin = EdgeInsets.zero, this.color = Colors.white, this.onTap});
  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.lg), border: Border.all(color: AppColors.border)),
      child: child,
    );
    return Padding(
      padding: margin,
      child: onTap == null ? box : Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(AppRadius.lg), onTap: onTap, child: box)),
    );
  }
}

/// "Featured Fabrics ........ View All"
class SectionTitle extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets padding;
  const SectionTitle(this.title, {super.key, this.action, this.onAction, this.padding = const EdgeInsets.fromLTRB(20, 22, 12, 10)});
  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(children: [
          Expanded(child: Text(title, style: ui(16.5, weight: FontWeight.w800))),
          if (action != null) TextButton(onPressed: onAction, style: TextButton.styleFrom(visualDensity: VisualDensity.compact), child: Text(action!, style: ui(13, color: AppColors.forest, weight: FontWeight.w700))),
        ]),
      );
}

/// Horizontal row of pill chips; the selected one is filled green.
class PillChips extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;
  final EdgeInsets padding;
  const PillChips({super.key, required this.options, required this.selected, required this.onSelected, this.padding = const EdgeInsets.symmetric(horizontal: 20)});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 38,
        child: ListView.separated(
          padding: padding, scrollDirection: Axis.horizontal, itemCount: options.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final o = options[i], on = o == selected;
            return Semantics(
              button: true, selected: on, label: o,
              child: GestureDetector(
                onTap: () => onSelected(o),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220), curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(horizontal: 16), alignment: Alignment.center,
                  decoration: BoxDecoration(color: on ? AppColors.forest : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: on ? AppColors.forest : AppColors.border)),
                  child: Text(o, style: ui(13, weight: FontWeight.w700, color: on ? Colors.white : AppColors.ink2)),
                ),
              ),
            );
          },
        ),
      );
}

/// Rounded search field. With [onTap] it acts as a button that opens the search screen.
class SearchBox extends StatelessWidget {
  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final FocusNode? focusNode;
  final Widget? trailing;
  const SearchBox({super.key, required this.hint, this.controller, this.onChanged, this.onTap, this.focusNode, this.trailing});
  @override
  Widget build(BuildContext context) => TextField(
        controller: controller, focusNode: focusNode, onChanged: onChanged, readOnly: onTap != null, onTap: onTap,
        textInputAction: TextInputAction.search, style: ui(14),
        decoration: InputDecoration(
          hintText: hint, prefixIcon: const Icon(Icons.search_rounded, size: 20), suffixIcon: trailing,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
        ),
      );
}

/// Icon with an optional count badge (cart, notifications).
class BadgeIcon extends StatelessWidget {
  final IconData icon;
  final int count;
  final VoidCallback onTap;
  final String label;
  final Color color;
  const BadgeIcon({super.key, required this.icon, required this.count, required this.onTap, required this.label, this.color = AppColors.ink});
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: label, onPressed: onTap,
        icon: Badge(isLabelVisible: count > 0, label: Text('$count'), backgroundColor: AppColors.cognac, textColor: Colors.white, child: Icon(icon, color: color)),
      );
}

/// ★ 4.8 (1.2k)
class RatingLine extends StatelessWidget {
  final double rating;
  final int? count;
  final double size;
  const RatingLine(this.rating, {super.key, this.count, this.size = 12.5});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.star_rounded, size: size + 3, color: AppColors.gold),
        const SizedBox(width: 2),
        Text(rating.toStringAsFixed(1), style: ui(size, weight: FontWeight.w800)),
        if (count != null) Text(' (${count! >= 1000 ? '${(count! / 1000).toStringAsFixed(1)}k' : count})', style: ui(size, color: AppColors.muted)),
      ]);
}

class DeliveryTag extends StatelessWidget {
  final String text;
  const DeliveryTag(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.local_shipping_outlined, size: 14, color: AppColors.success),
        const SizedBox(width: 4),
        Text(text, style: ui(11.5, color: AppColors.success, weight: FontWeight.w700)),
      ]);
}

/// Circle with initials — used for designers (no stock photos needed).
class Monogram extends StatelessWidget {
  final String name;
  final String hex;
  final double size;
  const Monogram(this.name, {super.key, required this.hex, this.size = 56});
  @override
  Widget build(BuildContext context) {
    final c = Color(int.parse(hex.replaceFirst('#', 'FF'), radix: 16));
    final initials = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).map((w) => w[0]).take(2).join().toUpperCase();
    return Container(
      width: size, height: size, alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c, Color.lerp(c, Colors.black, .25)!])),
      child: Text(initials, style: display(size * .36, color: Colors.white)),
    );
  }
}

/// Small round icon tile (feature icons on detail pages, profile rows).
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color bg, fg;
  final double size;
  const IconTile(this.icon, {super.key, this.bg = AppColors.forest100, this.fg = AppColors.forest, this.size = 40});
  @override
  Widget build(BuildContext context) => Container(width: size, height: size, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * .3)), child: Icon(icon, color: fg, size: size * .5));
}

/// Cart → Address → Payment → Confirm
class StepIndicator extends StatelessWidget {
  final List<String> steps;
  final int current;
  const StepIndicator({super.key, required this.steps, required this.current});
  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 0; i < steps.length; i++) ...[
          AnimatedContainer(
            duration: const Duration(milliseconds: 300), width: 22, height: 22, alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: i <= current ? AppColors.forest : Colors.white, border: Border.all(color: i <= current ? AppColors.forest : AppColors.border, width: 1.5)),
            child: i < current ? const Icon(Icons.check_rounded, size: 13, color: Colors.white) : Text('${i + 1}', style: ui(11, weight: FontWeight.w800, color: i <= current ? Colors.white : AppColors.muted)),
          ),
          const SizedBox(width: 5),
          Text(steps[i], style: ui(11.5, weight: i == current ? FontWeight.w800 : FontWeight.w600, color: i <= current ? AppColors.ink : AppColors.muted)),
          if (i < steps.length - 1) Expanded(child: Container(height: 1.5, margin: const EdgeInsets.symmetric(horizontal: 6), color: i < current ? AppColors.forest : AppColors.border)),
        ],
      ]);
}

/// Label / value row (order summary, specifications).
class KeyValue extends StatelessWidget {
  final String k, v;
  final bool bold;
  const KeyValue(this.k, this.v, {super.key, this.bold = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(k, style: ui(bold ? 15.5 : 13.5, weight: bold ? FontWeight.w800 : FontWeight.w500, color: bold ? AppColors.ink : AppColors.muted))),
          const SizedBox(width: 12),
          Flexible(child: AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: Text(v, key: ValueKey(v), textAlign: TextAlign.right, style: ui(bold ? 16 : 13.5, weight: FontWeight.w800)))),
        ]),
      );
}

/// Standard back-arrow app bar used on pushed screens.
PreferredSizeWidget simpleBar(BuildContext context, String title, {List<Widget>? actions}) => AppBar(
      leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), tooltip: 'Back', onPressed: () => Navigator.maybePop(context)),
      title: Text(title), actions: actions,
    );
