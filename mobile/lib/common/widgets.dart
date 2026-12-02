// Reusable UI pieces mirroring web/shared/ui.js + brand.css (logo, food art, veg mark, badges, chips, sheets, toasts).
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../models/catalog.dart';
import '../services/api_client.dart';

// ---------------- feedback ----------------
void toast(BuildContext context, String msg, {int ms = 2200}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), duration: Duration(milliseconds: ms)));
}

/// Runs a server action; on failure shows the server's message as a toast (like FP.api.call) and returns null.
Future<T?> runAction<T>(BuildContext context, Future<T> Function() fn, {int ms = 3200}) async {
  try {
    return await fn();
  } on ApiException catch (e) {
    if (context.mounted) toast(context, e.message, ms: ms);
    return null;
  }
}

/// Bottom sheet (UI.sheet). The builder gets a setState for local sheet state.
Future<T?> showFpSheet<T>(BuildContext context, Widget Function(BuildContext context, StateSetter setSheet) builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), child: builder(ctx, setSheet)),
      ),
    ),
  );
}

Future<bool> confirmDialog(BuildContext context, String message, {String yes = 'OK', String no = 'Cancel'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(message),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: Text(no)), TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes))],
    ),
  );
  return r ?? false;
}

// ---------------- brand ----------------
class PawMark extends StatelessWidget {
  const PawMark({super.key, this.size = 38, this.bg = FP.pine, this.fg = FP.cream});
  final double size;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _PawPainter(bg, fg));
}

class _PawPainter extends CustomPainter {
  _PawPainter(this.bg, this.fg);
  final Color bg, fg;
  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 64;
    c.drawCircle(Offset(32 * k, 32 * k), 32 * k, Paint()..color = bg);
    final p = Paint()..color = fg;
    void e(double x, double y, double rx, double ry, double deg) {
      c.save();
      c.translate(x * k, y * k);
      c.rotate(deg * 3.14159265 / 180);
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: rx * 2 * k, height: ry * 2 * k), p);
      c.restore();
    }

    e(32, 36, 9.5, 8, 0);
    e(21.5, 25, 3.6, 4.6, -18);
    e(28, 19.5, 3.6, 4.8, -6);
    e(36, 19.5, 3.6, 4.8, 6);
    e(42.5, 25, 3.6, 4.6, 18);
  }

  @override
  bool shouldRepaint(_PawPainter o) => o.bg != bg || o.fg != fg;
}

/// "FoodPeto" logo with optional suffix (e.g. PARTNER), as UI.logo().
class Logo extends StatelessWidget {
  const Logo({super.key, this.suffix, this.light = false, this.size = 20});
  final String? suffix;
  final bool light;
  final double size;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        PawMark(size: size * 1.9, bg: light ? FP.cream : FP.pine, fg: light ? FP.pineDeep : FP.cream),
        const SizedBox(width: 10),
        Text.rich(TextSpan(style: FP.display(size, color: light ? FP.cream : FP.ink), children: [
          const TextSpan(text: 'Food'),
          TextSpan(text: 'Peto', style: TextStyle(color: light ? FP.cream : FP.pine)),
        ])),
        if (suffix != null) ...[
          const SizedBox(width: 6),
          Text(suffix!.toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1, color: light ? FP.gold : FP.mustardDeep)),
        ],
      ]);
}

/// Dish illustration from recipe.art = [emoji, emoji2, emoji3, color1, color2] (UI.foodArt).
class FoodArt extends StatelessWidget {
  const FoodArt(this.recipe, {super.key, this.size = 96});
  final Recipe? recipe;
  final double size;

  static Color _hex(String h, Color d) {
    final s = h.replaceFirst('#', '');
    final v = int.tryParse(s.length == 6 ? 'FF$s' : s, radix: 16);
    return v == null ? d : Color(v);
  }

  @override
  Widget build(BuildContext context) {
    final art = recipe?.art ?? const [];
    final a = art.isNotEmpty ? art[0] : '🍲';
    final b = art.length > 1 ? art[1] : '';
    final c = art.length > 2 ? art[2] : '';
    final c1 = _hex(art.length > 3 ? art[3] : '#F4EAD5', FP.mustardSoft);
    final c2 = _hex(art.length > 4 ? art[4] : '#E7CF9F', FP.mustardSoft);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: RadialGradient(center: const Alignment(-0.4, -0.5), radius: 1.1, colors: [c1, c2]),
      ),
      child: Stack(children: [
        if (size >= 70 && c.isNotEmpty) Positioned(left: size * .1, top: size * .1, child: Text(c, style: TextStyle(fontSize: size * .17))),
        Center(child: Text(a, style: TextStyle(fontSize: size * .46, shadows: const [Shadow(color: Color(0x2E000000), blurRadius: 8, offset: Offset(0, 6))]))),
        if (size >= 56 && b.isNotEmpty) Positioned(right: size * .1, bottom: size * .1, child: Text(b, style: TextStyle(fontSize: size * .22))),
      ]),
    );
  }
}

/// Veg / non-veg / egg mark (UI.vmark).
class VMark extends StatelessWidget {
  const VMark(this.diet, {super.key});
  final String diet;
  @override
  Widget build(BuildContext context) {
    final color = diet == 'nonveg' ? FP.nonveg : diet == 'egg' ? FP.mustard : FP.veg;
    return Tooltip(
      message: diet == 'nonveg' ? 'Non-veg' : diet == 'egg' ? 'Contains egg' : 'Veg',
      child: Container(
        width: 15,
        height: 15,
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: color, width: 1.6), borderRadius: BorderRadius.circular(3)),
        alignment: Alignment.center,
        child: diet == 'nonveg'
            ? CustomPaint(size: const Size(8, 7), painter: _Triangle(color))
            : Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      ),
    );
  }
}

class _Triangle extends CustomPainter {
  _Triangle(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size s) => c.drawPath(Path()..moveTo(s.width / 2, 0)..lineTo(s.width, s.height)..lineTo(0, s.height)..close(), Paint()..color = color);
  @override
  bool shouldRepaint(_Triangle o) => o.color != color;
}

class FpBadge extends StatelessWidget {
  const FpBadge(this.text, {super.key, this.tone = Tone.sage, this.fontSize = 11.5});
  final String text;
  final Tone tone;
  final double fontSize;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = FP.tone(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99), border: tone == Tone.line ? Border.all(color: FP.line) : null),
      child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: fontSize, letterSpacing: .2)),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) {
    final s = statusOf(status);
    return FpBadge(s.short, tone: s.tone);
  }
}

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color = FP.pine});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(), style: FP.eyebrow.copyWith(color: color));
}

/// Pill chip (.chip / .chip.on).
class FpChip extends StatelessWidget {
  const FpChip(this.label, {super.key, this.on = false, this.onTap, this.danger = false});
  final String label;
  final bool on, danger;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final onColor = danger ? FP.danger : FP.pine;
    return Material(
      color: on ? onColor : Colors.white,
      shape: StadiumBorder(side: BorderSide(color: on ? onColor : FP.line)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: on ? FP.creamSoft : FP.ink)),
        ),
      ),
    );
  }
}

/// Segmented buttons (.seg).
class FpSeg<T> extends StatelessWidget {
  const FpSeg({super.key, required this.options, required this.value, required this.onChanged});
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: FP.line)),
        child: Row(children: [
          for (final (v, l) in options)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(color: v == value ? FP.pine : Colors.transparent, borderRadius: BorderRadius.circular(99)),
                  alignment: Alignment.center,
                  child: Text(l, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: v == value ? FP.creamSoft : FP.inkSoft)),
                ),
              ),
            ),
        ]),
      );
}

class FpCard extends StatelessWidget {
  const FpCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.onTap, this.border, this.margin, this.gradient});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final VoidCallback? onTap;
  final BorderSide? border;
  final Gradient? gradient;
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    final box = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? Colors.white) : null,
        gradient: gradient,
        borderRadius: radius,
        border: Border.fromBorderSide(border ?? BorderSide(color: FP.line.withValues(alpha: color == null && gradient == null ? .6 : 0))),
        boxShadow: color == null && gradient == null ? const [BoxShadow(color: Color(0x143D5C3A), blurRadius: 12, offset: Offset(0, 2))] : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: radius, onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
    return box;
  }
}

/// Section with a heading row (.section-title).
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, this.eyebrow, required this.title, this.action, this.onAction, this.size = 21});
  final String? eyebrow;
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final double size;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (eyebrow != null) Eyebrow(eyebrow!),
              Text(title, style: FP.display(size)),
            ]),
          ),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!, style: const TextStyle(fontSize: 13))),
        ]),
      );
}

class Kv extends StatelessWidget {
  const Kv(this.k, this.v, {super.key, this.style, this.vWidget, this.kWidget});
  final String k;
  final String v;
  final TextStyle? style;
  final Widget? vWidget, kWidget;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: DefaultTextStyle.merge(
          style: style ?? const TextStyle(fontSize: 14),
          // Label on the left, value right-aligned (.kv: space-between); a long value may take up to ~60% of the row.
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: kWidget ?? Text(k)),
            const SizedBox(width: 12),
            Expanded(flex: 4, child: Align(alignment: Alignment.topRight, child: vWidget ?? Text(v, textAlign: TextAlign.right))),
          ]),
        ),
      );
}

class DashedLine extends StatelessWidget {
  const DashedLine({super.key, this.margin = const EdgeInsets.symmetric(vertical: 10)});
  final EdgeInsetsGeometry margin;
  @override
  Widget build(BuildContext context) => Padding(
        padding: margin,
        child: LayoutBuilder(
          builder: (_, c) => Row(
            children: List.generate((c.maxWidth / 9).floor(), (_) => Container(width: 5, height: 1.4, margin: const EdgeInsets.only(right: 4), color: FP.line)),
          ),
        ),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.emoji, this.title, this.text, this.action});
  final String emoji;
  final String? title, text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(28, 40, 28, 28),
        child: Column(children: [
          Text(emoji, style: const TextStyle(fontSize: 52)),
          if (title != null) ...[const SizedBox(height: 8), Text(title!, textAlign: TextAlign.center, style: FP.display(21))],
          if (text != null) ...[const SizedBox(height: 6), Text(text!, textAlign: TextAlign.center, style: FP.small)],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      );
}

class SignOff extends StatelessWidget {
  const SignOff(this.text, {super.key, this.small});
  final String text;
  final String? small;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 36, 24, 120),
        child: Column(children: [
          Text(text, textAlign: TextAlign.center, style: FP.display(30, color: FP.line)),
          if (small != null) ...[const SizedBox(height: 10), Text(small!, textAlign: TextAlign.center, style: FP.tiny.copyWith(color: FP.inkFaint))],
        ]),
      );
}

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.online, this.text = 'Reconnecting to FoodPeto…'});
  final bool online;
  final String text;
  @override
  Widget build(BuildContext context) => AnimatedSize(
        duration: const Duration(milliseconds: 200),
        child: online
            ? const SizedBox(width: double.infinity)
            : Container(
                width: double.infinity,
                color: FP.danger,
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)),
              ),
      );
}

class Avatar extends StatelessWidget {
  const Avatar(this.text, {super.key, this.size = 40, this.bg = FP.pine, this.fg = Colors.white, this.fontSize});
  final String text;
  final double size;
  final Color bg, fg;
  final double? fontSize;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w900, fontSize: fontSize ?? size * .42)),
      );
}

String initial(String s) => s.isEmpty ? '?' : s.characters.first.toUpperCase();

/// Small round radio dot (.radio / .radio.on).
class RadioDot extends StatelessWidget {
  const RadioDot(this.on, {super.key});
  final bool on;
  @override
  Widget build(BuildContext context) => Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? FP.pine : FP.line, width: on ? 6 : 2), color: Colors.white),
      );
}

/// Section block used by the cart / track screens (.c-section).
class CSection extends StatelessWidget {
  const CSection({super.key, required this.child, this.color, this.onTap, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final Color? color;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => FpCard(margin: const EdgeInsets.fromLTRB(16, 12, 16, 0), padding: padding, color: color, onTap: onTap, child: child);
}
