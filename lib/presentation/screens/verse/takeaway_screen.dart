import 'package:flutter/material.dart';

import '../../../data/services/content_db.dart';
import '../../../data/services/takeaway_game.dart';
import '../../design/q_kit.dart';

/// TakeAway.dc.html — arrange the verse words game. Starts with today's
/// verse, then «آية جديدة» brings another from the daily verses.
class TakeAwayScreen extends StatefulWidget {
  const TakeAwayScreen({super.key});

  @override
  State<TakeAwayScreen> createState() => _TakeAwayScreenState();
}

class _TakeAwayScreenState extends State<TakeAwayScreen> {
  TakeAwayDeck? _deck;
  TakeAwayRound? _round;
  bool _loaded = false;

  List<int> _picked = [];
  bool _reveal = false;

  List<String> get _words => _round?.shuffled ?? const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    (String, String)? today;
    try {
      final c = await DailyDb.forDate(
        DateTime.now(),
        has: (c) => (c.verse ?? '').isNotEmpty,
      );
      if (c != null) today = (c.verse!, c.verseRef ?? '');
    } catch (_) {}
    final deck = TakeAwayDeck(today: today);
    try {
      await deck.load();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _deck = deck;
      _round = deck.next();
      _loaded = true;
    });
  }

  void _nextVerse() => setState(() {
    _round = _deck?.next() ?? _round;
    _picked = [];
    _reveal = false;
  });

  @override
  Widget build(BuildContext context) {
    final round = _round;
    if (round == null) {
      return QPage(
        child: Column(
          children: [
            const QHeader(title: 'آية تيك آواي', subtitle: 'العب واحفظ'),
            Expanded(
              child: Center(
                child: _loaded
                    ? Text(
                        'مفيش آيات دلوقتي، جرّب تاني بعدين',
                        style: QT.plex(15, c: QC.muted),
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
          ],
        ),
      );
    }
    final done = _picked.length == _words.length;
    final correct = done && round.isCorrect(_picked);
    final wrong = done && !correct;
    final reveal = _reveal && !correct;

    final children = <Widget>[
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              'رتّب كلمات الآية',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: QT.plex(16, w: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          QPill(
            round.ref,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          ),
        ],
      ),
      _answerBox(),
      if (correct)
        _banner(QI.star, 'برافو! رتّبت الآية صح', QC.greenSoft, QC.greenDark),
      if (wrong)
        _banner(
          QI.refresh,
          'قربت! اضغط على كلمة علشان ترجّعها وجرّب تاني',
          QC.roseSoft,
          QC.brownDark,
        ),
      if (reveal)
        QCard(
          radius: 16,
          padding: const EdgeInsets.all(14),
          child: Text(
            round.full,
            textAlign: TextAlign.center,
            style: QT.kufi(17, h: 1.8),
          ),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [for (var i = 0; i < _words.length; i++) _chip(i)],
        ),
      ),
    ];

    final spaced = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) spaced.add(const SizedBox(height: 16));
      spaced.add(children[i]);
    }

    return QPage(
      child: Column(
        children: [
          const QHeader(title: 'آية تيك آواي', subtitle: 'العب واحفظ'),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight - 40),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...spaced,
                        const Spacer(),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: QButton.outline(
                                label: 'اظهر الآية',
                                leadingIcon: QI.eye,
                                onTap: () => setState(() => _reveal = true),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: QButton(
                                label: 'آية جديدة',
                                leadingIcon: QI.refresh,
                                onTap: _nextVerse,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _answerBox() {
    return Container(
      constraints: const BoxConstraints(minHeight: 150),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: QC.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: QC.border, width: 1.5),
      ),
      child: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: QPatternBar(opacity: 0.45),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  const SizedBox(width: double.infinity, height: 8),
                  for (var k = 0; k < _picked.length; k++)
                    QTap(
                      radius: 12,
                      onTap: () => setState(() {
                        _picked = List.of(_picked)..removeAt(k);
                      }),
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: QC.tan,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(_words[_picked[k]], style: QT.kufi(17)),
                        ),
                      ),
                    ),
                  if (_picked.isEmpty)
                    Text(
                      'اضغط على الكلمات بالترتيب الصح…',
                      style: QT.plex(14, c: QC.faint),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _banner(String icon, String text, Color bg, Color fg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        QIcon(icon, size: 22, color: fg),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: QT.plex(15, w: FontWeight.w700, c: fg),
          ),
        ),
      ],
    ),
  );

  Widget _chip(int i) {
    final used = _picked.contains(i);
    if (used) {
      return CustomPaint(
        painter: _DashedRRect(color: QC.dashed, radius: 14),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Center(
            widthFactor: 1,
            child: Text(_words[i], style: QT.kufi(17, c: QC.dashedText)),
          ),
        ),
      );
    }
    return GestureDetector(
      onTap: () => setState(() => _picked = [..._picked, i]),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: QC.brown,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: QC.brownDark, offset: Offset(0, 4))],
        ),
        child: Center(
          widthFactor: 1,
          child: Text(_words[i], style: QT.kufi(17, c: QC.white)),
        ),
      ),
    );
  }
}

class _DashedRRect extends CustomPainter {
  final Color color;
  final double radius;
  _DashedRRect({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    ).deflate(0.75);
    final path = Path()..addRRect(rect);
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) => old.color != color;
}
