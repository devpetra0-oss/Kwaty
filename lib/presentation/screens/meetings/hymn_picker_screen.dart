import 'package:flutter/material.dart';
import '../../../data/services/hymn_db.dart';
import '../../../data/services/meeting_store.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';
import 'meetings_common.dart';

/// HymnPicker.dc.html — اجتماع جديد · اختار الترانيم (step 2 of 3)
class HymnPickerScreen extends StatefulWidget {
  const HymnPickerScreen({super.key});
  @override
  State<HymnPickerScreen> createState() => _HymnPickerScreenState();
}

class _HymnPickerScreenState extends State<HymnPickerScreen> {
  final d = MeetingDraft.instance;
  int _tab = 0;
  static const _tabs = ['كل الترانيم', 'المفضلة', 'اتقالت قبل كده'];

  List<Hymn>? _all, _favs, _sung;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final all = await HymnDb.all();
      final favs = await HymnDb.byIds(await MeetingsDb.favoriteHymns());
      final sung = await HymnDb.byIds(await MeetingsDb.sungBefore());
      if (!mounted) return;
      setState(() {
        _all = all;
        _favs = favs;
        _sung = sung;
      });
    } catch (_) {
      if (mounted) setState(() => _all = _favs = _sung = const []);
    }
  }

  List<Hymn>? get _list => switch (_tab) {
    1 => _favs,
    2 => _sung,
    _ => _all,
  };

  void _next() {
    // Opened from "إضافة" on the arrange screen → just go back to it.
    if (d.addingMore) {
      Navigator.of(context).pop();
      return;
    }
    d.addingMore = true; // anything added later gets the "جديدة" badge
    Navigator.of(context).pushNamed(Routes.meetingNew);
  }

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          QHeader(
            title: d.editing == null ? 'اجتماع جديد' : 'تعديل الاجتماع',
            subtitle: 'اختار الترانيم',
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: d,
              builder: (context, _) {
                final list = _list;
                return CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                      sliver: SliverList.list(
                        children: [
                          const StepBar(current: 2),
                          const SizedBox(height: 12),
                          _searchLink(),
                          const SizedBox(height: 12),
                          _tabsBar(),
                          const SizedBox(height: 12),
                          const MHint(
                            'دوس على الترانيم بالترتيب، والرقم هو مكانها في الاجتماع',
                          ),
                        ],
                      ),
                    ),
                    if (list == null)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: QSkeleton.list(count: 8, height: 64),
                        ),
                      )
                    else if (list.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            _tab == 1
                                ? 'لسه مفيش ترانيم في المفضلة.\nدوس ♡ وانت فاتح أي ترنيمة'
                                : 'مفيش ترانيم هنا لسه',
                            textAlign: TextAlign.center,
                            style: QT.plex(14, c: QC.muted),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                        sliver: SliverHymnListBox(
                          count: list.length,
                          builder: (_, i) => HymnSelectRow(
                            key: ValueKey(list[i].id),
                            title: list[i].title,
                            number: d.numberOf(list[i]),
                            onTap: () => d.toggle(list[i]),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          SelectionBar(onNext: _next),
        ],
      ),
    );
  }

  Widget _searchLink() => QTap(
    radius: 16,
    onTap: () => Navigator.of(context).pushNamed(Routes.hymnSearch),
    child: Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: QC.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: QC.border, width: 1.5),
      ),
      child: Row(
        children: [
          QIcon(MI.search, size: 20, color: QC.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'ابحث باسم الترنيمة أو بكلمة منها',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: QT.plex(15, c: MC.hint),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _tabsBar() => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: MC.track,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        for (var i = 0; i < _tabs.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Semantics(
              button: true,
              selected: i == _tab,
              child: GestureDetector(
                onTap: () => setState(() => _tab = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 38,
                  decoration: BoxDecoration(
                    color: i == _tab ? QC.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: i == _tab
                        ? [
                            BoxShadow(
                              color: QC.text.withValues(alpha: 0.08),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _tabs[i],
                    style: QT.plex(
                      13,
                      w: FontWeight.w700,
                      c: i == _tab ? QC.brown : QC.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
