import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../data/services/daily_journey.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';

/// «رحلتك النهاردة» on the home: today's three steps as circles.
/// A step turns gold with a
/// check once its page was opened today; the next one is outlined in gold,
/// the later ones faint.
class JourneyPath extends StatefulWidget {
  const JourneyPath({super.key, required this.onOpen});

  /// Opens a step's page (its route).
  final void Function(String route) onOpen;

  @override
  State<JourneyPath> createState() => _JourneyPathState();
}

class _Step {
  const _Step(this.route, this.icon, this.title, this.subtitle);
  final String route, icon, title, subtitle;
}

class _JourneyPathState extends State<JourneyPath> {
  static const _steps = [
    _Step(Routes.dailyNewDay, QI.sun, 'يوم جديد', 'فكرة لليوم'),
    _Step(Routes.dailyTraining, QI.target, 'تدريب يومي', 'خطوة عملية'),
    _Step(Routes.dailyPrayer, QI.candle, 'صلاة ارتجالية', 'كلّم ربنا'),
  ];
  static const _circle = 56.0;

  @override
  void initState() {
    super.initState();
    DailyJourney.load(); // today's progress (a new day starts empty)
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Set<String>>(
    valueListenable: DailyJourney.done,
    builder: (context, done, _) {
      final isDone = [for (final s in _steps) done.contains(s.route)];
      final next = isDone.indexOf(false); // -1: all done
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const QSectionTitle('رحلتك النهاردة'),
          const SizedBox(height: 12),
          QCard(
            radius: 20,
            padding: const EdgeInsets.fromLTRB(6, 16, 6, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < _steps.length; i++)
                  Expanded(
                    child: _stepView(
                      _steps[i],
                      isDone[i]
                          ? _State.done
                          : i == next
                          ? _State.next
                          : _State.later,
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _stepView(_Step s, _State state) => Semantics(
    button: true,
    label: '${s.title}${state == _State.done ? '، خلصت' : ''}',
    child: QTap(
      radius: 16,
      onTap: () => widget.onOpen(s.route),
      child: Column(
        children: [
          SizedBox(
            width: _circle,
            height: _circle,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _CirclePainter(state),
                    child: Center(
                      child: QIcon(
                        s.icon,
                        size: 24,
                        color: switch (state) {
                          _State.done => QC.white,
                          _State.next => QC.brown,
                          _State.later => QC.dashedText,
                        },
                      ),
                    ),
                  ),
                ),
                if (state == _State.done)
                  Positioned(
                    left: -2,
                    bottom: -2,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: QC.brownDark,
                        shape: BoxShape.circle,
                        border: Border.all(color: QC.white, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: const QIcon(
                        '<path d="M5 12l5 5 9-10"/>',
                        size: 11,
                        color: QC.white,
                        stroke: 3,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(s.title, textAlign: TextAlign.center, style: QT.kufi(13)),
          const SizedBox(height: 2),
          Text(
            s.subtitle,
            textAlign: TextAlign.center,
            style: QT.plex(11.5, c: QC.muted),
          ),
        ],
      ),
    ),
  );
}

enum _State { done, next, later }

/// A step's circle: gold disc when done, a dashed ring otherwise (gold for
/// the next step, faint for the later ones).
class _CirclePainter extends CustomPainter {
  const _CirclePainter(this.state);
  final _State state;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    if (state == _State.done) {
      canvas.drawCircle(c, r, Paint()..color = QC.gold);
      return;
    }
    canvas.drawCircle(c, r - 1, Paint()..color = QC.surface);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = state == _State.next ? QC.gold : QC.dashed;
    const dashes = 22;
    const sweep = 2 * math.pi / dashes;
    final rect = Rect.fromCircle(center: c, radius: r - 1);
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * sweep, sweep * 0.55, false, ring);
    }
  }

  @override
  bool shouldRepaint(_CirclePainter old) => old.state != state;
}
