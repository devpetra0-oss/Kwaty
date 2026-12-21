import 'dart:async';
import 'dart:ui' show PathMetric;
import 'package:flutter/material.dart';
import '../../../data/services/hymn_db.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import 'meetings_common.dart';

/// MeetingNew.dc.html — اجتماع جديد · رتّب وعدّل الترانيم (step 2 of 3)
class MeetingNewScreen extends StatefulWidget {
  const MeetingNewScreen({super.key});
  @override
  State<MeetingNewScreen> createState() => _MeetingNewScreenState();
}

class _MeetingNewScreenState extends State<MeetingNewScreen> {
  final d = MeetingDraft.instance;
  (int, Hymn)? _removed;
  bool _saving = false;
  Timer? _toastTimer;

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  void _remove(int i) {
    final h = d.hymns[i];
    d.removeAt(i);
    _toastTimer?.cancel();
    setState(() => _removed = (i, h));
    _toastTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _removed = null);
    });
  }

  void _undo() {
    final r = _removed;
    if (r == null) return;
    d.insert(r.$1, r.$2);
    _toastTimer?.cancel();
    setState(() => _removed = null);
  }

  void _addMore() {
    // The picker pops straight back here on "التالي" while addingMore is set;
    // hymns picked meanwhile get the "جديدة" badge.
    d.addingMore = true;
    Navigator.of(context).pushNamed(Routes.hymnPicker);
  }

  Future<void> _next() async {
    if (d.hymns.isEmpty) {
      qToast(context, 'ضيف ترنيمة واحدة على الأقل');
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final m = await d.save();
      if (!mounted) return;
      // Back from the QR screen's «تعديل» → just return to it.
      final a = ModalRoute.of(context)?.settings.arguments;
      if (a is Map && a['fromQr'] == true) {
        Navigator.of(context).pop();
      } else {
        // The creation screens are done: swap them for the meeting itself,
        // with the QR on top — back from the QR opens the meeting to start
        // the hymns, and back again returns to where «اجتماع جديد» began.
        const flow = {
          Routes.meetingDetails,
          Routes.hymnPicker,
          Routes.hymnSearch,
          Routes.meetingNew,
        };
        final nav = Navigator.of(context);
        nav.pushNamedAndRemoveUntil(
          Routes.meetingJoin,
          (r) => !flow.contains(r.settings.name),
          arguments: <String, dynamic>{'id': m.id},
        );
        nav.pushNamed(
          Routes.meetingQr,
          arguments: <String, dynamic>{'id': m.id},
        );
      }
    } catch (_) {
      if (mounted) qToast(context, 'معرفناش نحفظ الاجتماع، جرّب تاني');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: d.editing == null ? 'اجتماع جديد' : 'تعديل الاجتماع',
            subtitle: 'رتّب وعدّل الترانيم',
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: d,
              builder: (context, _) => Stack(
                children: [
                  CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                        sliver: SliverList.list(
                          children: [
                            const StepBar(current: 2),
                            const SizedBox(height: 12),
                            _summaryCard(),
                            const SizedBox(height: 12),
                            _listHeader(),
                            const SizedBox(height: 8),
                            _howTo(),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        sliver: SliverReorderableList(
                          itemCount: d.hymns.length,
                          onReorder: d.reorder,
                          proxyDecorator: (child, _, anim) => Material(
                            color: Colors.transparent,
                            elevation: 6 * anim.value,
                            shadowColor: QC.text.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(16),
                            child: child,
                          ),
                          itemBuilder: (context, i) => Padding(
                            key: ValueKey(d.hymns[i].id),
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _row(i),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 80),
                        sliver: SliverToBoxAdapter(child: _addMoreButton()),
                      ),
                    ],
                  ),
                  if (_removed != null)
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 12,
                      child: _undoToast(_removed!.$2),
                    ),
                ],
              ),
            ),
          ),
          MBottomBar(
            child: MNextButton(
              label: d.editing == null ? 'التالي: إنشاء QR' : 'حفظ وعرض الـ QR',
              icon: MI.qr,
              iconFirst: true,
              onTap: _next,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard() => QTap(
    radius: 16,
    onTap: () => Navigator.of(
      context,
    ).pushNamed(Routes.meetingDetails, arguments: {'edit': true}),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: QC.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: QC.border),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 40,
            decoration: BoxDecoration(
              color: d.color,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: QT.kufi(15, w: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  '${d.dateText} · ${d.timeText} · ${d.typeName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: QT.plex(12.5, c: QC.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          QIcon(MI.pencil, size: 16, color: QC.brown),
          const SizedBox(width: 4),
          Text(
            'تعديل',
            style: QT.plex(13, w: FontWeight.w600, c: QC.brown),
          ),
        ],
      ),
    ),
  );

  Widget _listHeader() => Row(
    children: [
      MSectionTitle(
        'ترانيم الاجتماع',
        suffix: Text(
          '(${ar(d.hymns.length)})',
          style: QT.plex(13, w: FontWeight.w500, c: QC.muted),
        ),
      ),
      const Spacer(),
      QTap(
        radius: 12,
        onTap: _addMore,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: QC.brown,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const QIcon(MI.plus, size: 16, color: QC.white, stroke: 2.4),
              const SizedBox(width: 4),
              Text('إضافة', style: QT.kufi(13, c: QC.white)),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _howTo() {
    final s = QT.plex(12.5, c: QC.muted);
    return Text.rich(
      TextSpan(
        style: s,
        children: [
          TextSpan(text: 'اسحب من '),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: QIcon(MI.grip, size: 14, color: QC.dashedText, stroke: 2.4),
          ),
          TextSpan(text: ' عشان تغيّر الترتيب، ودوس '),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: QIcon(MI.trash, size: 14, color: MC.deleteFg),
          ),
          TextSpan(text: ' عشان تشيل ترنيمة'),
        ],
      ),
    );
  }

  Widget _row(int i) {
    final h = d.hymns[i];
    final isNew = d.fresh.contains(h.id);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(6, 8, 10, 8),
      decoration: BoxDecoration(
        color: QC.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isNew ? QC.leafSoft : QC.border,
          width: isNew ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: i,
            child: Semantics(
              label: 'اسحب لتغيير الترتيب',
              child: SizedBox(
                width: 28,
                height: 40,
                child: Center(
                  child: QIcon(
                    MI.grip,
                    size: 20,
                    color: QC.dashedText,
                    stroke: 2.4,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: QC.brown, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(
              ar(i + 1),
              style: QT.kufi(14, w: FontWeight.w800, c: QC.white),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(h.title, style: QT.plex(15, w: FontWeight.w600)),
          ),
          if (isNew) ...[
            const SizedBox(width: 10),
            QPill(
              'جديدة',
              bg: QC.greenSoft,
              fg: QC.green,
              fontSize: 11,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            ),
          ],
          const SizedBox(width: 10),
          Semantics(
            button: true,
            label: 'احذف ${h.title}',
            child: QTap(
              radius: 12,
              onTap: () => _remove(i),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: MC.deleteBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: const QIcon(MI.trash, size: 18, color: MC.deleteFg),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _addMoreButton() => QTap(
    radius: 14,
    onTap: _addMore,
    child: CustomPaint(
      painter: _DashedBorder(color: QC.brown, radius: 14, width: 1.5),
      child: SizedBox(
        height: 48,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            QIcon(MI.plus, size: 18, color: QC.brown, stroke: 2.2),
            const SizedBox(width: 8),
            Text('إضافة ترانيم تانية', style: QT.kufi(15, c: QC.brown)),
          ],
        ),
      ),
    ),
  );

  Widget _undoToast(Hymn h) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: QC.text,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: QC.text.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'اتشالت «${h.title}»',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: QT.plex(13.5, c: MC.toastText),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: _undo,
            child: Text(
              'تراجع',
              style: QT.kufi(14, w: FontWeight.w800, c: QC.gold),
            ),
          ),
        ],
      ),
    ),
  );
}

class _DashedBorder extends CustomPainter {
  final Color color;
  final double radius;
  final double width;
  _DashedBorder({
    required this.color,
    required this.radius,
    required this.width,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(width / 2),
      Radius.circular(radius),
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final PathMetric m in (Path()..addRRect(r)).computeMetrics()) {
      for (double t = 0; t < m.length; t += 7) {
        canvas.drawPath(m.extractPath(t, (t + 4).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
