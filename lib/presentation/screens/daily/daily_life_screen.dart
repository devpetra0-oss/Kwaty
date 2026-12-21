import 'package:flutter/material.dart';
import '../../design/q_kit.dart';
import 'daily_common.dart';

/// DailyLife.dc.html — centred quote hero, no article. The day's thought
/// comes from Daily.xml («Info»).
class DailyLifeScreen extends StatelessWidget {
  const DailyLifeScreen({super.key});

  @override
  Widget build(BuildContext context) => DailyScaffold(
    title: 'حياتي أحلى',
    has: (c) => c.thought != null,
    copyText: (c) => c.thought!,
    builder: (context, scale, _, c) => [_hero(c.thought!, scale)],
  );

  Widget _hero(String quote, double scale) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Container(
      color: QC.ochre,
      padding: const EdgeInsets.fromLTRB(24, 34, 24, 30),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // design: left:-18 top:-18 relative to the card edge
          const Positioned(
            left: -42,
            top: -52,
            child: QCross(size: 110, color: QC.white, opacity: 0.08),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: QPill(
                  'فكرة اليوم',
                  bg: QC.surface,
                  fg: QC.ochre,
                  fontSize: 12,
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 34,
                child: OverflowBox(
                  maxHeight: 80,
                  alignment: Alignment.topCenter,
                  child: Text(
                    '«',
                    textAlign: TextAlign.center,
                    style: QT.amiri(
                      64,
                      c: QC.white.withValues(alpha: 0.35),
                      h: 0.6,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                quote,
                textAlign: TextAlign.center,
                style: QT.amiri(
                  27 * scale,
                  w: FontWeight.w700,
                  c: QC.white,
                  h: 1.8,
                ),
              ),
              const SizedBox(height: 14),
              const Center(child: QCross(size: 22, color: QC.white)),
            ],
          ),
        ],
      ),
    ),
  );
}
