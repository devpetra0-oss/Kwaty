import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../data/services/hymn_db.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import 'meetings_common.dart';

/// HymnSearch.dc.html — البحث عن ترنيمة داخل اختيار الترانيم
class HymnSearchScreen extends StatefulWidget {
  const HymnSearchScreen({super.key});
  @override
  State<HymnSearchScreen> createState() => _HymnSearchScreenState();
}

class _HymnSearchScreenState extends State<HymnSearchScreen> {
  final d = MeetingDraft.instance;
  final _q = TextEditingController();
  final _focus = FocusNode();
  static const _recentKey = 'hymn_recent_searches';
  List<String> _recent = const [];
  List<Hymn> _results = const [];
  String _shown = ''; // query the results are for
  Timer? _debounce;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    try {
      final p = await SharedPreferences.getInstance();
      final r = p.getStringList(_recentKey) ?? const [];
      if (mounted) setState(() => _recent = r);
    } catch (_) {}
  }

  /// Remembers a search the user picked a hymn from.
  Future<void> _remember(String q) async {
    q = q.trim();
    if (q.isEmpty) return;
    final r = [q, ..._recent.where((e) => e != q)].take(6).toList();
    setState(() => _recent = r);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_recentKey, r);
    } catch (_) {}
  }

  void _onChanged(String v) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () => _search(v));
  }

  Future<void> _search(String v) async {
    final id = ++_seq;
    final q = v.trim();
    final r = q.isEmpty ? const <Hymn>[] : await HymnDb.search(q);
    if (!mounted || id != _seq) return;
    setState(() {
      _results = r;
      _shown = q;
    });
  }

  void _setQuery(String v) {
    _q.value = TextEditingValue(
      text: v,
      selection: TextSelection.collapsed(offset: v.length),
    );
    _debounce?.cancel();
    setState(() {});
    _search(v);
  }

  void _next() {
    if (d.addingMore) {
      Navigator.of(
        context,
      ).popUntil((r) => r.settings.name == Routes.meetingNew || r.isFirst);
    } else {
      d.addingMore = true;
      Navigator.of(context).pushReplacementNamed(Routes.meetingNew);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _shown;
    final results = _q.text.trim().isEmpty ? const <Hymn>[] : _results;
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
              builder: (context, _) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const StepBar(current: 2),
                    const SizedBox(height: 12),
                    _searchRow(),
                    const SizedBox(height: 12),
                    if (q.isNotEmpty && _q.text.trim().isNotEmpty) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'نتايج «$q»',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: QT.kufi(15),
                            ),
                          ),
                          Text(
                            hymnsCount(results.length),
                            style: QT.plex(13, c: QC.muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (results.isNotEmpty) ...[
                        HymnListBox(
                          children: [
                            for (final h in results.take(60))
                              HymnSelectRow(
                                key: ValueKey(h.id),
                                title: h.title,
                                highlight: q,
                                number: d.numberOf(h),
                                onTap: () {
                                  if (d.numberOf(h) == null) _remember(q);
                                  d.toggle(h);
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                    const MHint('مش لاقي الترنيمة؟ جرّب تكتب جزء من كلامها'),
                    if (_recent.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'بحثت عنهم قبل كده',
                        style: QT.plex(13, w: FontWeight.w700, c: QC.muted),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [for (final r in _recent) _recentChip(r)],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          SelectionBar(onNext: _next),
        ],
      ),
    );
  }

  Widget _searchRow() => Row(
    children: [
      Expanded(
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: QC.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: QC.brown, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: QC.brown.withValues(alpha: 0.08),
                spreadRadius: 4,
              ),
            ],
          ),
          child: Row(
            children: [
              QIcon(MI.search, size: 20, color: QC.brown),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _q,
                  focusNode: _focus,
                  onChanged: _onChanged,
                  autofocus: true,
                  style: QT.plex(16, w: FontWeight.w600),
                  cursorColor: QC.brown,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: 'ابحث عن ترنيمة',
                    hintStyle: QT.plex(16, c: QC.faint),
                  ),
                ),
              ),
              if (_q.text.isNotEmpty) ...[
                const SizedBox(width: 10),
                Semantics(
                  button: true,
                  label: 'مسح',
                  child: GestureDetector(
                    onTap: () {
                      _setQuery('');
                      _focus.requestFocus();
                    },
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: QC.tan,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: QIcon(
                        MI.close,
                        size: 14,
                        color: QC.muted,
                        stroke: 2.2,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(width: 10),
      GestureDetector(
        onTap: () => Navigator.of(context).maybePop(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
          child: Text(
            'إلغاء',
            style: QT.plex(14, w: FontWeight.w700, c: QC.brown),
          ),
        ),
      ),
    ],
  );

  Widget _recentChip(String r) => QTap(
    radius: 999,
    onTap: () => _setQuery(r),
    child: Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: QC.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: QC.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          QIcon(MI.clock, size: 14, color: QC.muted),
          const SizedBox(width: 6),
          Text(r, style: QT.plex(13)),
        ],
      ),
    ),
  );
}
