import 'package:flutter/material.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/meeting_live.dart';
import '../../../data/services/meeting_store.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../main_shell.dart';
import 'meetings_common.dart';

/// Meetings.dc.html — اجتماعات الترانيم
class MeetingsScreen extends StatefulWidget {
  const MeetingsScreen({super.key});
  @override
  State<MeetingsScreen> createState() => _MeetingsScreenState();
}

class _MeetingsScreenState extends State<MeetingsScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  List<Meeting> _meetings = const [];
  bool _joining = false;

  @override
  void initState() {
    super.initState();
    MeetingsDb.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    MeetingsDb.changes.removeListener(_load);
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await MeetingsDb.all();
      if (mounted) setState(() => _meetings = list);
    } catch (_) {}
  }

  Future<void> _joinByCode(String code) async {
    if (_joining) return;
    setState(() => _joining = true);
    try {
      final m = await MeetingLive.joinByCode(code);
      if (!mounted) return;
      _code.clear();
      Navigator.of(
        context,
      ).pushNamed(Routes.meetingJoin, arguments: {'id': m.id});
    } on ApiException catch (e) {
      if (mounted) {
        qToast(
          context,
          e.statusCode == 404 ? 'مفيش اجتماع بالكود ده' : e.message,
        );
      }
    } catch (_) {
      if (mounted) qToast(context, 'معرفناش ندخل الاجتماع، جرّب تاني');
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Future<void> _confirmDelete(Meeting m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('تمسح «${m.name}»؟', style: QT.kufi(17)),
        content: Text(
          m.mine
              ? 'الاجتماع هيتشال من على موبايلك.'
              : 'هيتشال من اجتماعاتك، وتقدر تنضم تاني بالـ QR.',
          style: QT.plex(14, c: QC.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text('لأ', style: QT.plex(14, c: QC.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              'امسح',
              style: QT.plex(14, w: FontWeight.w700, c: MC.deleteFg),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await MeetingsDb.delete(m.id);
  }

  void _onCode(String v) {
    final up = v.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (up != v) {
      _code.value = TextEditingValue(
        text: up,
        selection: TextSelection.collapsed(offset: up.length),
      );
    }
    setState(() {});
    if (up.length == 4) {
      _focus.unfocus();
      _joinByCode(up);
    }
  }

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: 'اجتماعات الترانيم',
            subtitle: 'اعمل اجتماع أو انضم لواحد',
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
                  _newCard(),
                  const SizedBox(height: 14),
                  _joinCard(),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        const MSectionTitle('اجتماعاتي'),
                        const Spacer(),
                        Text(
                          _meetingsCount(_meetings.length),
                          style: QT.plex(13, c: QC.muted),
                        ),
                      ],
                    ),
                  ),
                  if (_meetings.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: Text(
                        'لسه مفيش اجتماعات. اعمل واحد جديد أو انضم بالـ QR',
                        textAlign: TextAlign.center,
                        style: QT.plex(14, c: QC.muted),
                      ),
                    ),
                  for (final m in _meetings) ...[
                    const SizedBox(height: 14),
                    _meetingCard(m),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _newCard() => QTap(
    radius: 24,
    onTap: () {
      MeetingDraft.instance.startNew();
      Navigator.of(context).pushNamed(Routes.meetingDetails);
    },
    child: Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: QC.brown,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        children: [
          const MWatermark(size: 100, offset: -16),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                _whiteBox(
                  const QIcon(MI.plus, size: 28, color: QC.white, stroke: 2.2),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'اجتماع جديد',
                        style: QT.kufi(18, w: FontWeight.w800, c: QC.white),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'اختار ترانيم ورتّبها واعمل لها QR',
                        style: QT.plex(13, c: QC.onBrownSoft),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                const QIcon(QI.chevron, size: 22, color: QC.white, stroke: 2.2),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _whiteBox(Widget child) => Container(
    width: 56,
    height: 56,
    decoration: BoxDecoration(
      color: QC.surface.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(18),
    ),
    alignment: Alignment.center,
    child: child,
  );

  Widget _joinCard() {
    final code = _code.text;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: QC.green,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _whiteBox(const QIcon(MI.people, size: 26, color: QC.white)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'انضم لاجتماع',
                      style: QT.kufi(18, w: FontWeight.w800, c: QC.white),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'امسح الـ QR أو اكتب الكود',
                      style: QT.plex(13, c: MC.greenOnText),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              QTap(
                radius: 14,
                onTap: () =>
                    Navigator.of(context).pushNamed(Routes.meetingScan),
                child: Container(
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: QC.surface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      QIcon(MI.scan, size: 20, color: QC.green),
                      const SizedBox(width: 6),
                      Text('سكان', style: QT.kufi(14, c: QC.green)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text('أو', style: QT.plex(13, c: MC.greenOnText)),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  label: 'كود الاجتماع',
                  textField: true,
                  child: GestureDetector(
                    onTap: () => _focus.requestFocus(),
                    child: Stack(
                      children: [
                        // Hidden field that actually receives the code.
                        Positioned.fill(
                          child: Opacity(
                            opacity: 0,
                            child: TextField(
                              controller: _code,
                              focusNode: _focus,
                              maxLength: 4,
                              autocorrect: false,
                              textCapitalization: TextCapitalization.characters,
                              onChanged: _onCode,
                              decoration: const InputDecoration(
                                counterText: '',
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              for (var i = 0; i < 4; i++) ...[
                                if (i > 0) const SizedBox(width: 6),
                                Flexible(
                                  child: Container(
                                    width: 44,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: QC.surface,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        width: 1.5,
                                        color: i < code.length
                                            ? QC.white
                                            : QC.white.withValues(alpha: 0.5),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      i < code.length ? code[i] : '',
                                      style: QT.kufi(
                                        20,
                                        w: FontWeight.w800,
                                        c: QC.green,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _meetingCard(Meeting m) => GestureDetector(
    onLongPress: () => _confirmDelete(m),
    child: QTap(
      radius: 20,
      onTap: () => Navigator.of(
        context,
      ).pushNamed(Routes.meetingJoin, arguments: {'id': m.id}),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: QC.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: QC.border),
        ),
        child: Row(
          children: [
            const QIconBox(icon: QI.music, size: 48, iconSize: 22, radius: 14),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: QT.kufi(15, w: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 8),
                      QPill(
                        m.upcoming ? 'جاي' : 'خلص',
                        bg: m.upcoming ? QC.greenSoft : MC.track,
                        fg: m.upcoming ? QC.green : QC.muted,
                        fontSize: 11,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${meetingDateText(m.date)} · ${hymnsCount(m.hymns.length)}${m.mine ? '' : ' · انضميت'}',
                    style: QT.plex(12.5, c: QC.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              button: true,
              label: 'عرض QR',
              child: QTap(
                radius: 12,
                onTap: () => Navigator.of(
                  context,
                ).pushNamed(Routes.meetingQr, arguments: {'id': m.id}),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: QC.border),
                  ),
                  alignment: Alignment.center,
                  child: QIcon(MI.qr, size: 18, color: QC.brown),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  static String _meetingsCount(int n) => switch (n) {
    0 => '',
    1 => 'اجتماع واحد',
    2 => 'اجتماعين',
    <= 10 => '${ar(n)} اجتماعات',
    _ => '${ar(n)} اجتماع',
  };
}
