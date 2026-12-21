import 'dart:async';

import 'package:flutter/material.dart';
import '../../../data/services/hymn_db.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import '../meetings/meetings_common.dart' show MeetingDraft;

/// Tab 2 — matches Hymns.dc.html (ترانيم مكتوبة): the old app's 1,972
/// hymns (assets/db/hymns.db) by first letter, with search.
class HymnsScreen extends StatefulWidget {
  const HymnsScreen({super.key});

  @override
  State<HymnsScreen> createState() => _HymnsScreenState();
}

class _HymnsScreenState extends State<HymnsScreen> {
  static const _letters = HymnDb.alphabet;

  static const _qr =
      '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><path d="M14 14h3v3h-3zM18 18h3v3h-3zM14 20h2M20 14v2"/>';
  static const _plus = '<path d="M12 5v14M5 12h14"/>';
  static const _scan =
      '<path d="M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3M4 12h16"/>';
  static const _search =
      '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>';

  int _letter = 0;
  String _query = '';
  List<Hymn>? _items;
  Timer? _debounce;
  int _seq = 0;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final id = ++_seq;
    final q = _query.trim();
    try {
      final r = q.isEmpty
          ? await HymnDb.byLetter(_letters[_letter])
          : await HymnDb.search(q);
      if (mounted && id == _seq) setState(() => _items = r);
    } catch (_) {
      if (mounted && id == _seq) setState(() => _items = const []);
    }
  }

  void _onQuery(String v) {
    setState(() => _query = v);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _load);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Container(
      color: QC.bg,
      child: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverList.list(
              children: [
                // Title
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const QCross(size: 20),
                          const SizedBox(width: 10),
                          Text(
                            'ترانيم مكتوبة',
                            style: QT.kufi(26, w: FontWeight.w800),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'كلمات الترانيم في جيبك',
                        style: QT.plex(14, c: QC.muted),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _searchBox(),
                      const SizedBox(height: 14),
                      _meetingCard(context),
                      const SizedBox(height: 14),
                    ],
                  ),
                ),
                // Letter strip (scrolls horizontally)
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: _letters.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final active = i == _letter && _query.trim().isEmpty;
                      return QTap(
                        radius: 12,
                        onTap: () {
                          _debounce?.cancel();
                          setState(() {
                            _letter = i;
                            _query = '';
                            _searchCtrl.clear();
                          });
                          _load();
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: active ? QC.brown : QC.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: active
                                ? null
                                : Border.all(color: QC.border),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            _letters[i],
                            style: QT.kufi(15, c: active ? QC.white : QC.text),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ),
            if (items == null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: QSkeleton.list(count: 8, height: 64),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: DecoratedSliver(
                  decoration: BoxDecoration(
                    color: QC.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: QC.border),
                  ),
                  sliver: SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    sliver: items.isEmpty
                        ? SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Text(
                                _query.trim().isEmpty
                                    ? 'مفيش ترانيم بالحرف ده'
                                    : 'مفيش ترانيم فيها «${_query.trim()}»',
                                textAlign: TextAlign.center,
                                style: QT.plex(14, c: QC.muted),
                              ),
                            ),
                          )
                        : SliverList.builder(
                            itemCount: items.length,
                            itemBuilder: (context, i) => _hymnRow(
                              context,
                              items[i],
                              last: i == items.length - 1,
                            ),
                          ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _searchBox() => Container(
    height: 52,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: QC.border, width: 1.5),
    ),
    child: Row(
      children: [
        QIcon(_search, size: 20, color: QC.muted),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: _searchCtrl,
            onChanged: _onQuery,
            style: QT.plex(15),
            cursorColor: QC.brown,
            decoration: InputDecoration(
              isCollapsed: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: 'ابحث باسم الترنيمة أو بكلمة منها',
              hintStyle: QT.plex(15, c: QC.faint),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _meetingCard(BuildContext context) {
    const translucent = Color(0x29FFFFFF); // rgba(255,255,255,0.16)
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        color: QC.brown,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Positioned(
              left: -30,
              top: -28,
              child: QCross(size: 80, color: QC.white, opacity: 0.08),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: translucent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: const QIcon(_qr, size: 22, color: QC.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'اجتماع ترانيم',
                            style: QT.kufi(15, w: FontWeight.w800, c: QC.white),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'رتّب ترانيم وشاركها بـ QR',
                            style: QT.plex(12, c: QC.onBrownSoft),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _pillButton(
                        label: 'اجتماع جديد',
                        icon: _plus,
                        bg: QC.surface,
                        fg: QC.brown,
                        stroke: 2.4,
                        onTap: () {
                          MeetingDraft.instance.startNew();
                          Navigator.of(
                            context,
                          ).pushNamed(Routes.meetingDetails);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _pillButton(
                        label: 'اجتماعاتي',
                        icon: QI.music,
                        bg: translucent,
                        fg: QC.white,
                        stroke: 2,
                        onTap: () =>
                            Navigator.of(context).pushNamed(Routes.meetings),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: 'امسح QR',
                      child: QTap(
                        radius: 12,
                        onTap: () =>
                            Navigator.of(context).pushNamed(Routes.meetingScan),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: translucent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: const QIcon(_scan, size: 20, color: QC.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _pillButton({
    required String label,
    required String icon,
    required Color bg,
    required Color fg,
    required double stroke,
    VoidCallback? onTap,
  }) => QTap(
    radius: 12,
    onTap: onTap,
    child: Container(
      height: 40,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          QIcon(icon, size: 16, color: fg, stroke: stroke),
          const SizedBox(width: 4),
          Text(label, style: QT.kufi(13, c: fg)),
        ],
      ),
    ),
  );

  Widget _hymnRow(BuildContext context, Hymn h, {required bool last}) => QTap(
    radius: 8,
    onTap: () => Navigator.of(
      context,
    ).pushNamed(Routes.hymnView, arguments: {'hymn': h.id}),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: QC.border)),
      ),
      child: Row(
        children: [
          const QIconBox(icon: QI.music, size: 36, iconSize: 18, radius: 10),
          const SizedBox(width: 12),
          Expanded(
            child: Text(h.title, style: QT.plex(15, w: FontWeight.w500)),
          ),
          QIcon(QI.chevron, size: 18, color: QC.muted),
        ],
      ),
    ),
  );
}
