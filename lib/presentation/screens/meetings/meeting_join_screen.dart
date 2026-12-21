import 'package:flutter/material.dart';
import '../../../data/services/hymn_db.dart';
import '../../../data/services/meeting_live.dart';
import '../../../data/services/meeting_store.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import '../main_shell.dart';
import 'meetings_common.dart';

/// MeetingJoin.dc.html — a meeting's hymns, with the one being sung now.
/// Arguments: {'id': meeting id}.
///
/// Joined meetings follow the host live (when the QR had a server code and
/// there's internet); the host's own taps move everyone.
class MeetingJoinScreen extends StatefulWidget {
  const MeetingJoinScreen({super.key});
  @override
  State<MeetingJoinScreen> createState() => _MeetingJoinScreenState();
}

class _MeetingJoinScreenState extends State<MeetingJoinScreen> {
  String? _id;
  Meeting? _m;
  List<Hymn> _hymns = const [];
  List<HymnSection> _preview = const [];
  int? _previewFor;
  MeetingFollower? _follower;
  bool _loaded = false;
  bool _everConnected = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_id == null) {
      final a = ModalRoute.of(context)?.settings.arguments;
      _id = a is Map ? a['id'] as String? : null;
      _load();
    }
  }

  @override
  void initState() {
    super.initState();
    MeetingsDb.changes.addListener(_refresh);
  }

  @override
  void dispose() {
    MeetingsDb.changes.removeListener(_refresh);
    _follower?.dispose();
    super.dispose();
  }

  /// The host's meeting got its code later (was offline) → update status.
  Future<void> _refresh() async {
    final m = _m;
    if (m == null || !m.mine) return;
    final fresh = await MeetingsDb.get(m.id);
    if (fresh != null && mounted && fresh.code != m.code) {
      setState(() {
        m
          ..code = fresh.code
          ..hostToken = fresh.hostToken;
      });
    }
  }

  Future<void> _load() async {
    try {
      final m = _id == null ? null : await MeetingsDb.get(_id!);
      final hymns = m == null ? const <Hymn>[] : await HymnDb.byIds(m.hymns);
      if (!mounted) return;
      setState(() {
        _m = m;
        _hymns = hymns;
        _loaded = true;
      });
      if (m != null) {
        final f = MeetingFollower(m);
        f.current.addListener(_onLive);
        f.connected.addListener(_onConnected);
        f.hymnsChanged.addListener(_onHymnsChanged);
        _follower = f;
        f.start();
        _loadPreview();
      }
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  /// The host changed the hymn list → show the new one.
  Future<void> _onHymnsChanged() async {
    final m = _m;
    if (m == null) return;
    final hymns = await HymnDb.byIds(m.hymns);
    if (!mounted) return;
    setState(() => _hymns = hymns);
    _previewFor = null;
    _loadPreview();
  }

  void _onLive() {
    setState(() {});
    _loadPreview();
  }

  void _onConnected() {
    if (_follower!.connected.value) _everConnected = true;
    setState(() {});
  }

  int get _cur {
    final m = _m;
    if (m == null || _hymns.isEmpty) return 0;
    return (_follower?.current.value ?? m.current).clamp(0, _hymns.length - 1);
  }

  Future<void> _loadPreview() async {
    if (_hymns.isEmpty) return;
    final h = _hymns[_cur];
    if (_previewFor == h.id) return;
    _previewFor = h.id;
    try {
      final s = await HymnDb.sections(h.id);
      if (mounted && _previewFor == h.id) setState(() => _preview = s);
    } catch (_) {}
  }

  Future<void> _open(int i) async {
    final m = _m;
    if (m == null) return;
    // The host opening a hymn moves everyone to it.
    if (m.mine || !(_follower?.active ?? false)) {
      await MeetingLive.setCurrent(m, i);
      if (mounted) {
        setState(() {});
        _loadPreview();
      }
    }
    if (!mounted) return;
    await Navigator.of(
      context,
    ).pushNamed(Routes.hymnView, arguments: {'meeting': m.id, 'index': i});
    // Pick up where the host / I moved to meanwhile.
    final fresh = await MeetingsDb.get(m.id);
    if (fresh != null && mounted) {
      setState(() => m.current = fresh.current);
      _loadPreview();
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _m;
    if (m == null) {
      return QPage(
        child: Column(
          children: [
            const QHeader(title: 'اجتماع'),
            Expanded(
              child: Center(
                child: _loaded
                    ? Text(
                        'الاجتماع ده مش موجود',
                        style: QT.plex(15, c: QC.muted),
                      )
                    : QSkeleton.list(count: 4),
              ),
            ),
          ],
        ),
      );
    }
    final total = _hymns.length;
    final cur = _cur;
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: m.name,
            subtitle:
                '${meetingDateText(m.date)} · ${meetingTimeText(m.minutes)}',
            onBack: () => Navigator.of(context).canPop()
                ? Navigator.of(context).pop()
                : MainShell.goTo(context, 2),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _status(m),
                  const SizedBox(height: 16),
                  if (total > 0) _nowCard(m, _hymns[cur], cur, total),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Container(
                      height: 6,
                      color: MC.track,
                      alignment: AlignmentDirectional.centerStart,
                      child: FractionallySizedBox(
                        widthFactor: total == 0 ? 0 : (cur + 1) / total,
                        heightFactor: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            color: QC.green,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _orderCard(cur),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _status(Meeting m) {
    final f = _follower;
    final (String text, Color color) = switch (()) {
      _ when m.mine && m.live => (
        'إنت المنظّم · الترنيمة اللي تفتحها بتتفتح عند الكل',
        QC.green,
      ),
      _ when m.mine && m.hostControls => (
        'مستنيين النت علشان الحضور يتابعوك',
        QC.amber,
      ),
      _ when m.mine => ('كل واحد بيتنقل بين الترانيم براحته', QC.muted),
      _ when f != null && f.active && f.connected.value => (
        'الاجتماع شغال دلوقتي · المنظّم بيحرّك الترانيم',
        QC.green,
      ),
      _ when f != null && f.active && _everConnected => (
        'النت فصل · هنكمّل لما يرجع',
        QC.amber,
      ),
      _ when f != null && f.active => (
        'مستنيين المنظّم يتصل بالنت · تقدر تتنقل براحتك',
        QC.amber,
      ),
      _ => ('اتنقل بين الترانيم براحتك', QC.muted),
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: QT.plex(13, w: FontWeight.w700, c: color),
          ),
        ),
      ],
    );
  }

  /// First lines to show on the card: the chorus if there is one.
  String get _previewText {
    if (_preview.isEmpty) return '';
    final s = _preview.firstWhere(
      (s) => s.chorus,
      orElse: () => _preview.first,
    );
    return s.lines.take(2).map(hymnLine).join('\n');
  }

  Widget _nowCard(Meeting m, Hymn h, int cur, int total) {
    final live = m.live || (_follower?.active ?? false);
    final preview = _previewText;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: QC.green,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        children: [
          const MWatermark(size: 100, offset: -16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    QPill(
                      live ? 'بنرنم دلوقتي' : 'وقفت عند',
                      bg: QC.surface,
                      fg: QC.green,
                      fontSize: 12,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'ترنيمة ${ar(cur + 1)} من ${ar(total)}',
                      style: QT.plex(13, c: MC.greenOnText),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  h.title,
                  style: QT.kufi(22, w: FontWeight.w800, c: QC.white),
                ),
                if (preview.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: QC.surface.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      preview,
                      textAlign: TextAlign.center,
                      style: QT.amiri(18, c: QC.white, h: 2),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: QTap(
                    radius: 12,
                    onTap: () => _open(cur),
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: QC.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'افتح الكلمات كاملة',
                            style: QT.kufi(14, c: QC.green),
                          ),
                          const SizedBox(width: 6),
                          QIcon(
                            QI.chevron,
                            size: 16,
                            color: QC.green,
                            stroke: 2.2,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _orderCard(int cur) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: QC.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Align(
          alignment: AlignmentDirectional.centerStart,
          child: MSectionTitle('ترتيب الترانيم'),
        ),
        const SizedBox(height: 4),
        for (var i = 0; i < _hymns.length; i++)
          _row(_hymns[i].title, i, cur, i == _hymns.length - 1),
      ],
    ),
  );

  Widget _row(String h, int i, int cur, bool last) {
    final done = i < cur;
    final now = i == cur;
    final circle = Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: done ? QC.greenSoft : (now ? QC.green : QC.tan),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: done
          ? QIcon(MI.check, size: 14, color: QC.green, stroke: 3)
          : Text(
              ar(i + 1),
              style: QT.plex(
                13,
                w: FontWeight.w700,
                c: now ? QC.white : QC.brown,
              ),
            ),
    );
    final row = Row(
      children: [
        circle,
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            h,
            style: QT.plex(
              15,
              w: now ? FontWeight.w700 : FontWeight.w600,
              c: done ? QC.muted : QC.text,
            ),
          ),
        ),
        const SizedBox(width: 12),
        now
            ? Text(
                'دلوقتي',
                style: QT.plex(12, w: FontWeight.w700, c: QC.green),
              )
            : QIcon(QI.chevron, size: 18, color: QC.muted),
      ],
    );
    if (now) {
      // design: highlighted pill bleeding 10px into the card padding
      return LayoutBuilder(
        builder: (context, c) => SizedBox(
          height: 48,
          child: OverflowBox(
            maxWidth: c.maxWidth + 20,
            minWidth: c.maxWidth + 20,
            child: QTap(
              radius: 12,
              onTap: () => _open(i),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: QC.greenPale,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: row,
              ),
            ),
          ),
        ),
      );
    }
    return QTap(
      radius: 0,
      onTap: () => _open(i),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: QC.border)),
        ),
        child: row,
      ),
    );
  }
}
