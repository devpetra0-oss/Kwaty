import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../data/services/reading_schedule.dart';
import '../../design/q_kit.dart';
import '../bible/bible_books_screen.dart' show arDigits;

const iCheck = '<path d="M5 12l5 5 9-10"/>';
const iCalendar =
    '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>';
const iFlame =
    '<path d="M12 3c1 3.5 5 5.5 5 10a5 5 0 0 1-10 0c0-2.5 1.5-4 2.5-5 .3 1.6 1.2 2.6 2.5 3 0-3-1-5.5 0-8z"/>';
const iBook =
    '<path d="M4 5a2 2 0 0 1 2-2h12v16H6a2 2 0 0 0-2 2z"/><path d="M4 21V5M8 7h6"/>';
const iMore =
    '<circle cx="12" cy="5" r="1.4"/><circle cx="12" cy="12" r="1.4"/><circle cx="12" cy="19" r="1.4"/>';
const iPlus = '<path d="M12 5v14M5 12h14"/>';
const iMinus = '<path d="M5 12h14"/>';

/// "٣ أيام" / "يوم واحد" / "يومين" / "١٥ يوم".
String daysPhrase(int n) => switch (n) {
  1 => 'يوم واحد',
  2 => 'يومين',
  >= 3 && <= 10 => '${arDigits(n)} أيام',
  _ => '${arDigits(n)} يوم',
};

/// "٣ أصحاحات" / "أصحاح واحد" / "أصحاحين".
String chaptersCount(int n) => switch (n) {
  1 => 'أصحاح واحد',
  2 => 'أصحاحين',
  >= 3 && <= 10 => '${arDigits(n)} أصحاحات',
  _ => '${arDigits(n)} أصحاح',
};

/// Round progress ring with the percent in the middle.
class ProgressRing extends StatelessWidget {
  final double value; // 0..1
  final double size;
  final double stroke;
  final Color color;
  final Color track;
  final Widget? center;
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 96,
    this.stroke = 9,
    required this.color,
    required this.track,
    this.center,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0, 1)),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => CustomPaint(
        painter: _RingPainter(v, stroke, color, track),
        child: child,
      ),
      child: Center(child: center),
    ),
  );
}

class _RingPainter extends CustomPainter {
  final double v;
  final double stroke;
  final Color color;
  final Color track;
  _RingPainter(this.v, this.stroke, this.color, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    if (v <= 0) return;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, fg);
  }

  @override
  bool shouldRepaint(_RingPainter o) =>
      o.v != v || o.color != color || o.track != track;
}

/// A day in the calendar grid: its number, colored by how it stands.
class DayDot extends StatelessWidget {
  final int day; // 0-based
  final DayState state;
  final VoidCallback? onTap;
  const DayDot({super.key, required this.day, required this.state, this.onTap});

  static String stateLabel(DayState s) => switch (s) {
    DayState.done => 'خلّصته',
    DayState.partial => 'قريت جزء',
    DayState.missed => 'فاتك',
    DayState.today => 'النهارده',
    DayState.future => 'لسه',
  };

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Color? ring) = switch (state) {
      DayState.done => (QC.green, QC.white, null),
      DayState.partial => (QC.goldSoft, QC.brown, QC.gold),
      DayState.missed => (QC.roseSoft, QC.red, null),
      DayState.today => (QC.surface, QC.brown, QC.brown),
      DayState.future => (QC.tan, QC.muted, null),
    };
    return Semantics(
      button: onTap != null,
      label: 'يوم ${arDigits(day + 1)}، ${stateLabel(state)}',
      child: QTap(
        onTap: onTap,
        radius: 999,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            border: ring == null ? null : Border.all(color: ring, width: 2),
          ),
          alignment: Alignment.center,
          child: state == DayState.done
              ? QIcon(iCheck, size: 16, color: fg)
              : Text(
                  arDigits(day + 1),
                  style: QT.plex(
                    12.5,
                    w: state == DayState.today
                        ? FontWeight.w800
                        : FontWeight.w600,
                    c: fg,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Round check box used for chapters and days.
class CheckCircle extends StatelessWidget {
  final bool checked;
  final double size;
  const CheckCircle({super.key, required this.checked, this.size = 26});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: checked ? QC.green : Colors.transparent,
      border: Border.all(color: checked ? QC.green : QC.border, width: 2),
    ),
    alignment: Alignment.center,
    child: checked ? QIcon(iCheck, size: size * 0.6, color: QC.white) : null,
  );
}
