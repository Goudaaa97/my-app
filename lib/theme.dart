import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'data.dart';

// ---------- brand colours (identical to the website / Kotlin app) ----------
const Color Red = Color(0xFFD7263D);
const Color Blue = Color(0xFF1B5FD1);
const Color Yel = Color(0xFFF2B705);
const Color Grn = Color(0xFF1F9D55);
const Color Rack = Color(0xFF18191C);
const Color DimTxt = Color(0xFFB9BCC3);
const List<Color> PCol = [Red, Blue, Yel, Grn];

class Pal {
  final bool dark;
  final Color bg, ink, mute, line, panel;
  const Pal(this.dark, this.bg, this.ink, this.mute, this.line, this.panel);
}

const Pal DarkPal = Pal(true, Color(0xFF111214), Color(0xFFF1F1F2), Color(0xFFA3A6AD), Color(0xFF2C2E33), Color(0xFF1C1D21));
const Pal LightPal = Pal(false, Color(0xFFFFFFFF), Color(0xFF141518), Color(0xFF5D6068), Color(0xFFE3E4E8), Color(0xFFF4F4F6));

const String CairoF = 'Cairo';
const String PlexF = 'Plex';

class PalScope extends InheritedWidget {
  final Pal pal;
  const PalScope({super.key, required this.pal, required super.child});
  static Pal of(BuildContext c) => (c.dependOnInheritedWidgetOfExactType<PalScope>()?.pal) ?? DarkPal;
  @override
  bool updateShouldNotify(PalScope old) => old.pal.dark != pal.dark;
}

Pal palOf(BuildContext c) => PalScope.of(c);

// ---------- text ----------
class T extends StatelessWidget {
  final String text;
  final double size;
  final FontWeight w;
  final Color? c;
  final String font;
  final TextAlign? align;
  final double? lh;
  final bool ltr;
  final int maxLines;
  final TextOverflow overflow;
  // raw: stored/user text (coach notes, typed notes). Shown exactly as written
  // in both languages, the same way the website shows it. Never translated.
  final bool raw;
  const T(this.text,
      {super.key,
      this.size = 16,
      this.w = FontWeight.normal,
      this.c,
      this.font = PlexF,
      this.align,
      this.lh,
      this.ltr = false,
      this.maxLines = 1 << 20,
      this.overflow = TextOverflow.clip,
      this.raw = false});

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    final s = Text(
      raw ? text : tr(text),
      textAlign: align,
      maxLines: maxLines,
      overflow: overflow,
      textDirection: ltr ? TextDirection.ltr : null,
      style: TextStyle(color: c ?? p.ink, fontSize: size, fontWeight: w, fontFamily: font, height: (lh ?? size * 1.5) / size),
    );
    return s;
  }
}

class TC extends StatelessWidget {
  final String text;
  final double size;
  final FontWeight w;
  final Color? c;
  final TextAlign? align;
  final double? lh;
  final int maxLines;
  const TC(this.text, {super.key, this.size = 16, this.w = FontWeight.w900, this.c, this.align, this.lh, this.maxLines = 1 << 20});

  @override
  Widget build(BuildContext context) =>
      T(text, size: size, w: w, c: c, font: CairoF, align: align, lh: lh ?? size * 1.2, maxLines: maxLines);
}

// ---------- buttons ----------
class Btn extends StatelessWidget {
  final String text;
  final Color? bg;
  final Color? fg;
  final bool enabled;
  final bool full;
  final VoidCallback onClick;
  final EdgeInsets padding;
  const Btn(this.text,
      {super.key,
      this.bg,
      this.fg,
      this.enabled = true,
      this.full = true,
      required this.onClick,
      this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 13)});

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    final b = Container(
      constraints: const BoxConstraints(minHeight: 50),
      decoration: BoxDecoration(color: bg ?? Red, borderRadius: BorderRadius.circular(12)),
      padding: padding,
      alignment: Alignment.center,
      child: TC(text, size: 17, w: FontWeight.w800, c: fg ?? Colors.white),
    );
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: GestureDetector(
        onTap: enabled ? onClick : null,
        child: full ? SizedBox(width: double.infinity, child: b) : b,
      ),
    );
  }
}

class GhostBtn extends StatelessWidget {
  final String text;
  final VoidCallback onClick;
  final bool full;
  const GhostBtn(this.text, {super.key, required this.onClick, this.full = true});
  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return Btn(text, bg: p.panel, fg: p.ink, onClick: onClick, full: full);
  }
}

class ChipBtn extends StatelessWidget {
  final String text;
  final bool on;
  final VoidCallback onClick;
  const ChipBtn(this.text, {super.key, this.on = false, required this.onClick});
  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return GestureDetector(
      onTap: onClick,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        decoration: BoxDecoration(
          color: on ? p.ink : p.bg,
          borderRadius: BorderRadius.circular(50),
          border: Border.all(color: on ? p.ink : p.line),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        alignment: Alignment.center,
        child: T(text, size: 14, w: FontWeight.w600, c: on ? p.bg : p.ink),
      ),
    );
  }
}

// ---------- field ----------
/// حقل إدخال بيملك الـcontroller بتاعه. قبل كده كان بيتعمل controller جديد مع كل
/// إعادة بناء (كل حرف)، فالمؤشر بيرجع لأول الحقل والكتابة بتطلع معكوسة.
class Field extends StatefulWidget {
  final String value;
  final ValueChanged<String> onChange;
  final String placeholder;
  final bool center;
  final TextInputType kb;
  final bool? dark;
  final bool password;
  final bool singleLine;
  final int minLines;
  final VoidCallback? onDone;
  final int maxLength;

  /// لاتيني/أرقام (إيميل، باسورد، تليفون، أوزان): اتجاه لاتيني ومحاذاة شمال
  /// حتى لو الشاشة عربي، والعنوان يفضل عربي.
  final bool latin;
  const Field(this.value,
      {super.key,
      required this.onChange,
      this.placeholder = '',
      this.center = false,
      this.kb = TextInputType.text,
      this.dark,
      this.password = false,
      this.singleLine = true,
      this.minLines = 1,
      this.onDone,
      this.maxLength = 400,
      this.latin = false});

  @override
  State<Field> createState() => _FieldState();
}

class _FieldState extends State<Field> {
  late final TextEditingController _c = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(Field old) {
    super.didUpdateWidget(old);
    // لو القيمة اتغيّرت من بره (تفريغ بعد خطأ، autofill) نحدّث الحقل
    if (widget.value != _c.text && !_c.selection.isValid) _c.text = widget.value;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    final bg = widget.dark == true ? const Color(0xFF24262B) : p.bg;
    final bd = widget.dark == true ? const Color(0xFF3A3D44) : p.line;
    final fg = widget.dark == true ? Colors.white : p.ink;
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: bd),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      constraints: BoxConstraints(minHeight: widget.singleLine ? 46 : 46),
      child: TextField(
        controller: _c,
        onChanged: widget.onChange,
        obscureText: widget.password,
        keyboardType: widget.kb,
        maxLines: widget.singleLine ? 1 : null,
        minLines: widget.singleLine ? 1 : widget.minLines,
        maxLength: widget.maxLength,
        textDirection: widget.latin ? TextDirection.ltr : null,
        textAlign: widget.center ? TextAlign.center : (widget.latin ? TextAlign.left : TextAlign.start),
        onSubmitted: widget.onDone == null ? null : (_) => widget.onDone!(),
        style: TextStyle(color: fg, fontSize: 16, fontFamily: PlexF),
        cursorColor: fg,
        decoration: InputDecoration(
          isDense: true,
          counterText: '',
          border: InputBorder.none,
          hintText: widget.placeholder.isEmpty ? null : tr(widget.placeholder),
          hintStyle: TextStyle(color: p.mute.withValues(alpha: 0.7), fontSize: 16, fontFamily: PlexF),
        ),
      ),
    );
  }
}

class Lbl extends StatelessWidget {
  final String label;
  final Color? c;
  final Widget child;
  const Lbl(this.label, {super.key, this.c, required this.child});
  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      T(label, size: 13, c: c ?? p.mute),
      const SizedBox(height: 4),
      child,
    ]);
  }
}

// ---------- select ----------
class SelectBox extends StatelessWidget {
  final List<List<String>> options;
  final String value;
  final ValueChanged<String> onPick;
  const SelectBox({super.key, required this.options, required this.value, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    final label = options.firstWhere((o) => o[0] == value, orElse: () => [value, value])[1];
    return PopupMenuButton<String>(
      color: p.panel,
      onSelected: onPick,
      itemBuilder: (_) => options
          .map((o) => PopupMenuItem<String>(value: o[0], height: 44, child: T(o[1], size: 15, c: p.ink)))
          .toList(),
      child: Container(
        decoration: BoxDecoration(
          color: p.bg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: p.line),
        ),
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(children: [
          Expanded(child: T(label, size: 16, maxLines: 1, overflow: TextOverflow.ellipsis)),
          T('▾', size: 14, c: p.mute),
        ]),
      ),
    );
  }
}

// ---------- containers ----------
class Panel extends StatelessWidget {
  final Color? startBar;
  final Widget child;
  final EdgeInsets padding;
  const Panel({super.key, this.startBar, required this.child, this.padding = const EdgeInsets.all(14)});
  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        color: p.panel,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (startBar != null) Container(width: 6, color: startBar),
            Expanded(child: Padding(padding: padding, child: child)),
          ]),
        ),
      ),
    );
  }
}

class BorderCard extends StatelessWidget {
  final Color? color;
  final bool faded;
  final Widget child;
  final EdgeInsets padding;
  const BorderCard({super.key, this.color, this.faded = false, required this.child, this.padding = const EdgeInsets.all(14)});
  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return Opacity(
      opacity: faded ? 0.72 : 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.line),
          ),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (color != null) Container(width: 6, color: color),
              Expanded(child: Padding(padding: padding, child: child)),
            ]),
          ),
        ),
      ),
    );
  }
}

class Meter extends StatelessWidget {
  final double frac;
  final Color color;
  final double height;
  const Meter(this.frac, this.color, {super.key, this.height = 14});
  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: frac.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOut,
      builder: (_, v, __) => ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: Container(
          height: height,
          color: p.panel,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: v,
              child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height / 2))),
            ),
          ),
        ),
      ),
    );
  }
}

class BulletList extends StatelessWidget {
  final List<String> items;
  final double size;
  final Color? c;
  final bool raw;
  const BulletList(this.items, {super.key, this.size = 14, this.c, this.raw = false});
  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: items
          .map((it) => Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T('•', size: size, c: c ?? p.ink),
                  const SizedBox(width: 8),
                  Expanded(child: T(it, size: size, c: c ?? p.ink, raw: raw)),
                ]),
              ))
          .toList(),
    );
  }
}

// ---------- logo ----------
class Logo extends StatelessWidget {
  final double size;
  const Logo({super.key, this.size = 120});
  // لازم عرض وارتفاع مقفولين: CustomPaint لوحده بياخد عرض الأب (مثلاً عرض
  // الشاشة جوه ListView) والرسم بيتكبر ويغطّي اللي تحته.
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _LogoPainter()),
      );
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size size) {
    // الرسم بيتمسك بأصغر بعد في المساحة المتاحة: لو الأب أعرض من الطلب
    // (زي ما بيحصل جوه ListView) الشعار ما يتكبّرش على حساب اللي تحته.
    final s = math.min(size.width, size.height) / 120;
    void r(double x, double y, double w, double h, double rx, Color col) {
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x * s, y * s, w * s, h * s), Radius.circular(rx * s)),
        Paint()..color = col,
      );
    }

    const k = Color(0xFF141518);
    r(0, 0, 120, 120, 28, Yel);
    r(10, 56, 100, 8, 4, k);
    r(17, 38, 9, 44, 3, Red);
    r(28, 30, 10, 60, 3, Blue);
    r(40, 46, 4, 28, 1.5, k);
    r(76, 46, 4, 28, 1.5, k);
    r(82, 30, 10, 60, 3, Blue);
    r(94, 38, 9, 44, 3, Red);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Simple section header used across screens.
class SectionTitle extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.text, {super.key, this.action, this.onAction});
  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: Row(children: [
        Expanded(child: TC(text, size: 18, w: FontWeight.w800)),
        if (action != null)
          GestureDetector(onTap: onAction, child: T(action!, size: 14, w: FontWeight.w600, c: p.mute)),
      ]),
    );
  }
}

double clampD(double v, double lo, double hi) => math.max(lo, math.min(hi, v));
