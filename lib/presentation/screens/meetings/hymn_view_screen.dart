import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../../data/services/hymn_db.dart';
import '../../../data/services/meeting_live.dart';
import '../../../data/services/meeting_store.dart';
import '../../../data/services/reading_font.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import 'meetings_common.dart';

/// HymnView.dc.html — الترنيمة مفتوحة.
/// Arguments: {'meeting': id, 'index': i} inside a meeting (with the
/// previous/next footer), or {'hymn': id} for one hymn from «ترانيم».
class HymnViewScreen extends StatefulWidget {
  const HymnViewScreen({super.key});
  @override
  State<HymnViewScreen> createState() => _HymnViewScreenState();
}

class _HymnViewScreenState extends State<HymnViewScreen>
    with ReadingFontListener {
  bool _started = false;
  Meeting? _meeting;
  List<Hymn> _hymns = const [];
  int _index = 0;
  List<HymnSection> _sections = const [];
  int? _sectionsFor;
  bool _loaded = false;

  /// 21 at medium; follows the shared reading size (Settings / pages).
  double get _font => 21 * ReadingFont.factor;
  int get _level => ReadingFont.level.value;
  bool _saved = false;
  bool _present = false;
  final _scroll = ScrollController();

  MeetingFollower? _follower;

  /// Attendee is on the hymn the host is on → keep following.
  bool _following = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final a = ModalRoute.of(context)?.settings.arguments;
    final map = a is Map ? a : const {};
    _load(map['meeting'] as String?, map['hymn'] as int?, map['index'] as int?);
  }

  @override
  void dispose() {
    _follower?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load(String? meetingId, int? hymnId, int? index) async {
    try {
      if (meetingId != null) {
        final m = await MeetingsDb.get(meetingId);
        if (m != null) {
          _meeting = m;
          _hymns = await HymnDb.byIds(m.hymns);
          _index = (index ?? m.current).clamp(
            0,
            _hymns.isEmpty ? 0 : _hymns.length - 1,
          );
          final f = MeetingFollower(m);
          if (f.active) {
            _following = index == null || index == m.current;
            f.current.addListener(_onLive);
            f.hymnsChanged.addListener(_onHymnsChanged);
            _follower = f..start();
          }
        }
      } else if (hymnId != null) {
        final h = await HymnDb.get(hymnId);
        if (h != null) _hymns = [h];
      }
      await _show(_index);
    } catch (_) {}
    if (mounted) setState(() => _loaded = true);
  }

  /// The host changed the hymn list → keep showing the same hymn.
  Future<void> _onHymnsChanged() async {
    final m = _meeting;
    if (m == null || _hymns.isEmpty) return;
    final showing = _hymns[_index].id;
    final hymns = await HymnDb.byIds(m.hymns);
    if (!mounted || hymns.isEmpty) return;
    final at = hymns.indexWhere((h) => h.id == showing);
    setState(() {
      _hymns = hymns;
      _index = at < 0 ? 0 : at;
    });
    final live = _follower?.current.value;
    if (_following && live != null) {
      _show(live);
    } else if (at < 0) {
      _show(0);
    }
  }

  /// The host moved: follow if I was on the hymn they were on.
  void _onLive() {
    final live = _follower?.current.value;
    if (live == null || !_following || live == _index) return;
    _show(live);
    if (mounted) qToast(context, 'المنظّم نقل للترنيمة ${ar(live + 1)}');
  }

  Future<void> _show(int i) async {
    if (_hymns.isEmpty) return;
    i = i.clamp(0, _hymns.length - 1);
    final h = _hymns[i];
    if (mounted) setState(() => _index = i);
    if (_sectionsFor == h.id) return;
    final s = await HymnDb.sections(h.id);
    var fav = false;
    try {
      fav = await MeetingsDb.isFavorite(h.id);
    } catch (_) {}
    if (!mounted || _hymns[_index].id != h.id) return;
    setState(() {
      _sections = s;
      _sectionsFor = h.id;
      _saved = fav;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Footer prev/next.
  void _go(int i) {
    final m = _meeting;
    if (m != null) {
      if (m.mine || !(_follower?.active ?? false)) {
        MeetingLive.setCurrent(m, i); // host: everyone moves
      } else {
        _following = i == _follower?.current.value;
      }
    }
    _show(i);
  }

  @override
  Widget build(BuildContext context) {
    final hymns = _hymns;
    final total = hymns.length;
    if (total == 0) {
      return QPage(
        child: Column(
          children: [
            const QHeader(title: 'ترنيمة'),
            Expanded(
              child: Center(
                child: _loaded
                    ? Text(
                        'الترنيمة دي مش موجودة',
                        style: QT.plex(15, c: QC.muted),
                      )
                    : QSkeleton.text(),
              ),
            ),
          ],
        ),
      );
    }
    final i = _index.clamp(0, total - 1);
    final title = hymns[i].title;
    return QPage(
      background: _present ? QC.brownDeep : QC.bg,
      child: Column(
        children: [
          if (!_present) ...[
            QHeader(
              title: title,
              subtitle: _meeting == null
                  ? 'ترانيم مكتوبة'
                  : 'ترنيمة ${ar(i + 1)} من ${ar(total)} · ${_meeting!.name}',
              trailing: _heartButton(),
            ),
            _toolbar(title),
          ] else
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: QSquareButton(
                  icon: MI.close,
                  semantic: 'خروج من وضع العرض',
                  background: Colors.transparent,
                  borderColor: QC.white.withValues(alpha: 0.3),
                  iconColor: QC.white,
                  onTap: () => setState(() => _present = false),
                ),
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_present) ...[
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: QT.kufi(22, w: FontWeight.w800, c: QC.white),
                    ),
                    const SizedBox(height: 14),
                  ],
                  ..._lyrics(),
                ],
              ),
            ),
          ),
          if (!_present && _meeting != null) _footer(hymns, i, total),
        ],
      ),
    );
  }

  Widget _heartButton() => Semantics(
    button: true,
    label: 'حفظ',
    child: QTap(
      radius: 12,
      onTap: () async {
        try {
          final on = await MeetingsDb.toggleFavorite(_hymns[_index].id);
          if (!mounted) return;
          setState(() => _saved = on);
          qToast(context, on ? 'اتحفظت في المفضلة' : 'اتشالت من المفضلة');
        } catch (_) {}
      },
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: QC.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: QC.border),
        ),
        alignment: Alignment.center,
        child: SizedBox(
          width: 18,
          height: 18,
          child: Stack(
            children: [
              if (_saved)
                QIcon(
                  '<path fill="#6E2A16" d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/>',
                  size: 18,
                  color: QC.brown,
                ),
              QIcon(QI.heart, size: 18, color: QC.brown),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _toolbar(String title) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
    child: Row(
      children: [
        _tool(
          onTap: () => ReadingFont.set(_level - 1),
          semantic: 'تصغير الخط',
          child: Text(
            'أ-',
            style: QT.kufi(13, w: FontWeight.w800, c: QC.brown),
          ),
        ),
        const SizedBox(width: 8),
        _tool(
          onTap: () => ReadingFont.set(_level + 1),
          semantic: 'تكبير الخط',
          child: Text(
            'أ+',
            style: QT.kufi(16, w: FontWeight.w800, c: QC.brown),
          ),
        ),
        const SizedBox(width: 8),
        _tool(
          onTap: () => setState(() => _present = true),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              QIcon(MI.screen, size: 18, color: QC.text),
              const SizedBox(width: 6),
              Text('وضع العرض', style: QT.plex(13, w: FontWeight.w600)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _tool(
          onTap: () =>
              SharePlus.instance.share(ShareParams(text: _shareText(title))),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              QIcon(QI.share, size: 18, color: QC.text),
              const SizedBox(width: 6),
              Text('مشاركة', style: QT.plex(13, w: FontWeight.w600)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _tool({
    required Widget child,
    required VoidCallback onTap,
    String? semantic,
  }) => Semantics(
    button: true,
    label: semantic,
    child: QTap(
      radius: 12,
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: QC.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: QC.border),
        ),
        alignment: Alignment.center,
        child: child,
      ),
    ),
  );

  TextStyle get _lyric =>
      QT.amiri(_font, c: _present ? QC.white : QC.text, h: 2);

  Widget _label(String t, Color bg, Color fg) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: QPill(
      t,
      bg: bg,
      fg: fg,
      fontSize: 12,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    ),
  );

  static const _ordinals = [
    'الأول',
    'الثاني',
    'الثالث',
    'الرابع',
    'الخامس',
    'السادس',
    'السابع',
    'الثامن',
    'التاسع',
    'العاشر',
  ];

  List<Widget> _lyrics() {
    final out = <Widget>[];
    final hasChorus = _sections.any((s) => s.chorus);
    final verses = _sections.where((s) => !s.chorus).length;
    var v = 0;
    for (var k = 0; k < _sections.length; k++) {
      final s = _sections[k];
      if (out.isNotEmpty) out.add(const SizedBox(height: 14));
      if (s.chorus) {
        out.add(_chorusBox(s.lines));
        continue;
      }
      final name = verses < 2
          ? null
          : v < _ordinals.length
          ? 'المقطع ${_ordinals[v]}'
          : 'المقطع ${ar(v + 1)}';
      v++;
      // "↻ القرار" after a stanza unless the chorus is written right after.
      final next = k + 1 < _sections.length ? _sections[k + 1] : null;
      out.add(
        _verse(
          name,
          s.lines,
          repeatChorus: hasChorus && !(next?.chorus ?? false),
        ),
      );
    }
    return out;
  }

  String _shareText(String title) {
    final b = StringBuffer('$title\n');
    for (final s in _sections) {
      b.write('\n');
      if (s.chorus) b.write('القرار:\n');
      for (final l in s.lines) {
        b.write('${hymnLine(l)}\n');
      }
    }
    b.write('\nمن تطبيق قوتي');
    return b.toString();
  }

  Widget _chorusBox(List<String> lines) => Container(
    decoration: BoxDecoration(
      color: _present ? QC.white.withValues(alpha: 0.08) : QC.tan,
      borderRadius: BorderRadius.circular(20),
    ),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        // inset -4px 0 0 #D4943A → 4px gold bar on the right edge (start in RTL)
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          child: Container(width: 4, color: QC.gold),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label('القرار', QC.white, QC.amber),
              const SizedBox(height: 2),
              for (final l in lines)
                Text(hymnLine(l), textAlign: TextAlign.center, style: _lyric),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _verse(
    String? name,
    List<String> lines, {
    bool repeatChorus = false,
  }) => Padding(
    padding: const EdgeInsets.all(4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (name != null) ...[
          _label(name, MC.selectedRow, QC.brown),
          const SizedBox(height: 2),
        ],
        for (final l in lines)
          Text(hymnLine(l), textAlign: TextAlign.center, style: _lyric),
        if (repeatChorus) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              QIcon(
                MI.repeat,
                size: 16,
                color: _present ? QC.goldSoft : QC.amber,
                stroke: 2,
              ),
              const SizedBox(width: 6),
              Text(
                'القرار',
                style: QT.plex(
                  13,
                  w: FontWeight.w600,
                  c: _present ? QC.goldSoft : QC.amber,
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );

  Widget _footer(List<Hymn> hymns, int i, int total) {
    final bottom = MediaQuery.of(context).padding.bottom;
    final hasPrev = i > 0;
    final hasNext = i < total - 1;
    return Container(
      height: 96 + bottom * 0.5,
      padding: EdgeInsets.fromLTRB(16, 0, 16, 10 + bottom * 0.5),
      decoration: BoxDecoration(
        color: QC.surface,
        border: Border(top: BorderSide(color: QC.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Opacity(
              opacity: hasPrev ? 1 : 0.35,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: hasPrev ? () => _go(i - 1) : null,
                child: Row(
                  children: [
                    QIcon(QI.back, size: 20, color: QC.brown, stroke: 2.2),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('السابقة', style: QT.plex(11, c: QC.muted)),
                          Text(
                            hasPrev ? hymns[i - 1].title : '—',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: QT.plex(13, w: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: QC.green,
              borderRadius: BorderRadius.circular(999),
            ),
            alignment: Alignment.center,
            child: Text(
              '${ar(i + 1)} / ${ar(total)}',
              style: QT.kufi(14, w: FontWeight.w800, c: QC.white),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Opacity(
              opacity: hasNext ? 1 : 0.35,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: hasNext ? () => _go(i + 1) : null,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('التالية', style: QT.plex(11, c: QC.muted)),
                          Text(
                            hasNext ? hymns[i + 1].title : '—',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: QT.plex(13, w: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    QIcon(QI.chevron, size: 20, color: QC.brown, stroke: 2.2),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
