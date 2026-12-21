import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../data/services/hymn_db.dart';
import '../../../data/services/meeting_live.dart';
import '../../../data/services/meeting_store.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import 'meetings_common.dart';

/// MeetingQR.dc.html — شارك الاجتماع.
/// Arguments: {'id': meeting id, 'fromEditor': bool}.
class MeetingQrScreen extends StatefulWidget {
  const MeetingQrScreen({super.key});
  @override
  State<MeetingQrScreen> createState() => _MeetingQrScreenState();
}

class _MeetingQrScreenState extends State<MeetingQrScreen> {
  final _cardKey = GlobalKey();
  String? _id;
  Meeting? _m;
  List<Hymn> _hymns = const [];
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_id == null) {
      final a = ModalRoute.of(context)?.settings.arguments;
      _id = a is Map ? a['id'] as String? : null;
      _id ??= MeetingDraft.instance.editing?.id;
      MeetingsDb.changes.addListener(_load);
      _load();
    }
  }

  @override
  void dispose() {
    MeetingsDb.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final id = _id;
    try {
      final m = id == null ? null : await MeetingsDb.get(id);
      final hymns = m == null ? const <Hymn>[] : await HymnDb.byIds(m.hymns);
      if (!mounted) return;
      setState(() {
        _m = m;
        _hymns = hymns;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  bool get _fromEditor {
    final a = ModalRoute.of(context)?.settings.arguments;
    return a is Map && a['fromEditor'] == true;
  }

  Future<void> _toggleHost() async {
    final m = _m;
    if (m == null) return;
    setState(() => m.hostControls = !m.hostControls);
    await MeetingsDb.save(m);
    await MeetingLive.publish(m.copy());
  }

  Future<void> _edit() async {
    final m = _m;
    if (m == null) return;
    final nav = Navigator.of(context);
    if (_fromEditor) {
      nav.pop();
      return;
    }
    await MeetingDraft.instance.load(m);
    nav.pushNamed(Routes.meetingNew, arguments: {'fromQr': true});
  }

  /// The brown QR card as a PNG.
  Future<XFile?> _image() async {
    try {
      final b =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return null;
      final img = await b.toImage(pixelRatio: 3);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return null;
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/quwwati_meeting_qr.png');
      await f.writeAsBytes(data.buffer.asUint8List());
      return XFile(f.path, mimeType: 'image/png');
    } catch (_) {
      return null;
    }
  }

  String _shareText(Meeting m) {
    final b = StringBuffer('اجتماع «${m.name}» على تطبيق قوتي\n')
      ..write('${meetingDateText(m.date)} · ${meetingTimeText(m.minutes)}\n');
    if (m.code != null) {
      b.write('ادخل بالكود: ${m.code}\n');
    } else {
      b.write('امسح الـ QR من «اجتماعات الترانيم» في التطبيق\n');
    }
    b.write('\nالترانيم:\n');
    for (var i = 0; i < _hymns.length; i++) {
      b.write('${ar(i + 1)}. ${_hymns[i].title}\n');
    }
    return b.toString().trim();
  }

  Future<void> _share() async {
    final m = _m;
    if (m == null) return;
    final img = await _image();
    await SharePlus.instance.share(
      ShareParams(text: _shareText(m), files: img == null ? null : [img]),
    );
  }

  Future<void> _saveImage() async {
    final img = await _image();
    if (!mounted) return;
    if (img == null) {
      qToast(context, 'معرفناش نعمل الصورة');
      return;
    }
    await SharePlus.instance.share(ShareParams(files: [img], text: _m?.name));
  }

  @override
  Widget build(BuildContext context) {
    final m = _m;
    return QPage(
      child: Column(
        children: [
          const QHeader(title: 'شارك الاجتماع'),
          Expanded(
            child: m == null
                ? Center(
                    child: _loaded
                        ? Text(
                            'الاجتماع ده مش موجود',
                            style: QT.plex(15, c: QC.muted),
                          )
                        : const QShimmer(
                            child: QBone(width: 220, height: 220, radius: 24),
                          ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        RepaintBoundary(key: _cardKey, child: _qrCard(m)),
                        const SizedBox(height: 16),
                        Text.rich(
                          TextSpan(
                            style: QT.plex(14, c: QC.muted, h: 1.7),
                            children: [
                              const TextSpan(
                                text: 'أي حد يعمل سكان للكود هيشوف الترانيم ',
                              ),
                              TextSpan(
                                text: 'بنفس الترتيب',
                                style: QT.plex(
                                  14,
                                  w: FontWeight.w700,
                                  c: QC.text,
                                  h: 1.7,
                                ),
                              ),
                              const TextSpan(text: ' اللي إنت حاطه'),
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: QButton(
                                label: 'شارك',
                                leadingIcon: QI.share,
                                bg: QC.green,
                                onTap: _share,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: QButton.outline(
                                label: 'حفظ كصورة',
                                leadingIcon: MI.download,
                                fg: QC.green,
                                onTap: _saveImage,
                              ),
                            ),
                          ],
                        ),
                        if (m.mine) ...[
                          const SizedBox(height: 16),
                          _hostToggle(m),
                        ],
                        const SizedBox(height: 16),
                        _orderCard(m),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _qrCard(Meeting m) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: QC.brown, // as in the design, whatever the meeting color
      borderRadius: BorderRadius.circular(28),
    ),
    child: Stack(
      // Center the content; the default (start) pushes it right in RTL.
      alignment: Alignment.topCenter,
      children: [
        const MWatermark(size: 120, offset: -20, opacity: 0.07),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Text(
                m.name,
                textAlign: TextAlign.center,
                style: QT.kufi(20, w: FontWeight.w800, c: QC.white),
              ),
              const SizedBox(height: 2),
              Text(
                '${meetingDateText(m.date)} · ${meetingTimeText(m.minutes)} · ${hymnsCount(m.hymns.length)}',
                textAlign: TextAlign.center,
                style: QT.plex(13, c: QC.onBrownSoft),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: QC.surface,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: MeetingQrCode(data: MeetingShare.encode(m), size: 196),
              ),
              if (m.code != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: QC.surface.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'أو ادخل بالكود',
                        style: QT.plex(13, c: QC.onBrownSoft),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        m.code!,
                        textDirection: TextDirection.ltr,
                        style: QT
                            .kufi(20, w: FontWeight.w800, c: QC.white)
                            .copyWith(letterSpacing: 3),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );

  Widget _hostToggle(Meeting m) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: QC.border),
    ),
    child: Row(
      children: [
        const QIconBox(icon: MI.people, size: 40, iconSize: 20, radius: 12),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'أنا اللي أحرّك الترانيم',
                style: QT.plex(15, w: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                m.code == null && m.hostControls
                    ? 'محتاج نت: لما يتوصل، أي ترنيمة تفتحها تتفتح عند الكل'
                    : 'لما تقلب للترنيمة اللي بعدها، تقلب عند الكل',
                style: QT.plex(12.5, c: QC.muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          button: true,
          toggled: m.hostControls,
          label: 'أنا اللي أحرّك الترانيم',
          child: GestureDetector(
            onTap: _toggleHost,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 52,
              height: 32,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: m.hostControls ? QC.green : QC.dashed,
                borderRadius: BorderRadius.circular(16),
              ),
              // design: knob at flex-end (left in RTL) when on
              alignment: m.hostControls
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: QC.surface,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _orderCard(Meeting m) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: QC.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const MSectionTitle('الترتيب'),
            const Spacer(),
            if (m.mine)
              GestureDetector(
                onTap: _edit,
                child: Text(
                  'تعديل',
                  style: QT.plex(13, w: FontWeight.w600, c: QC.brown),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var i = 0; i < _hymns.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              border: i < _hymns.length - 1
                  ? Border(bottom: BorderSide(color: QC.border))
                  : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: QC.tan,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    ar(i + 1),
                    style: QT.plex(12, w: FontWeight.w700, c: QC.brown),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(_hymns[i].title, style: QT.plex(14))),
              ],
            ),
          ),
      ],
    ),
  );
}
