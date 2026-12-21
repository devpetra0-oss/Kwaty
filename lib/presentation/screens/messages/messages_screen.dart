import 'package:flutter/material.dart';
import '../../../data/models/question.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/seen_answers.dart';
import '../verse/verse_screen.dart' show arabicDateLabel, toArabicDigits;
import '../../design/q_kit.dart';
import '../../design/q_shimmer.dart';

/// Inbox.dc.html — بريدك (conversation with فريق قوتي)
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  static const _lock =
      '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>';
  static const _check = '<path d="M5 12l5 5 9-10"/>';
  static const _clock =
      '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>';

  final _api = ApiService();
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  List<Question> _questions = []; // oldest first
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _questions.isEmpty;
      _error = null;
    });
    try {
      final list = await _api.questions();
      list.sort((a, b) => a.submittedAt.compareTo(b.submittedAt));
      await SeenAnswers.markSeen(list);
      if (!mounted) return;
      setState(() {
        _questions = list;
        _loading = false;
      });
      _scrollToEnd(jump: true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  void _scrollToEnd({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      jump
          ? _scroll.jumpTo(end)
          : _scroll.animateTo(
              end,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            );
    });
  }

  Future<void> _send() async {
    final t = _ctrl.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final q = await _api.askQuestion(t);
      if (!mounted) return;
      setState(() {
        _questions = [..._questions, q];
        _ctrl.clear();
      });
      _scrollToEnd();
    } on ApiException catch (e) {
      if (mounted) qToast(context, e.field('body') ?? e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  static String _time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '${toArabicDigits('$h:$m')} ${d.hour < 12 ? 'ص' : 'م'}';
  }

  static String _day(DateTime d) {
    final now = DateTime.now();
    final day = DateTime(d.year, d.month, d.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'النهاردة';
    if (diff == 1) return 'امبارح';
    return arabicDateLabel(d);
  }

  List<Widget> _thread() {
    final out = <Widget>[];
    String? lastDay;
    void pill(DateTime d) {
      final label = _day(d);
      if (label == lastDay) return;
      lastDay = label;
      out
        ..add(const SizedBox(height: 8))
        ..add(Center(child: _datePill(label)))
        ..add(const SizedBox(height: 8));
    }

    for (final q in _questions) {
      pill(q.submittedAt);
      out.add(_mine(q.body, _time(q.submittedAt), delivered: true));
      if (q.answered && (q.answer ?? '').isNotEmpty) {
        final at = q.answeredAt ?? q.submittedAt;
        pill(at);
        out.add(
          _theirs(
            avatar: true,
            children: [
              Text(
                'فريق قوتي',
                style: QT.plex(12, w: FontWeight.w800, c: QC.brown),
              ),
              const SizedBox(height: 6),
              SelectableText(q.answer!, style: QT.plex(14, h: 1.65)),
              if ((q.answerReference ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                _reference(q.answerReference!),
              ],
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(_time(at), style: QT.plex(10.5, c: QC.muted)),
              ),
            ],
          ),
        );
      } else {
        out.add(
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  QIcon.raw(_clock, size: 13, color: QC.muted),
                  const SizedBox(width: 4),
                  Text('في انتظار الرد', style: QT.plex(11.5, c: QC.muted)),
                ],
              ),
            ),
          ),
        );
      }
      out.add(const SizedBox(height: 8));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = QSkeleton.fill(
        QSkeleton.list(count: 5, height: 104, leading: false),
      );
    } else if (_error != null && _questions.isEmpty) {
      body = _message(
        icon: QI.refresh,
        title: _error!,
        action: 'جرّب تاني',
        onAction: _load,
      );
    } else if (_questions.isEmpty) {
      body = _message(
        icon: QI.chat,
        title: 'لسه ما سألتش أي سؤال',
        subtitle: 'اكتب سؤالك تحت، وهيوصلك الرد هنا',
      );
    } else {
      body = RefreshIndicator(
        color: QC.brown,
        onRefresh: _load,
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          children: [
            Center(child: _privacyNote()),
            ..._thread(),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: QC.bg,
      body: Column(
        children: [
          _header(context),
          Expanded(child: body),
          _composer(context),
        ],
      ),
    );
  }

  Widget _message({
    required String icon,
    required String title,
    String? subtitle,
    String? action,
    VoidCallback? onAction,
  }) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          QIconBox(icon: icon, size: 64, iconSize: 30),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: QT.kufi(16)),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: QT.plex(14, c: QC.muted),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: 160,
              child: QButton.outline(
                label: action,
                onTap: onAction,
                height: 46,
              ),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _header(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(
      20,
      16 + MediaQuery.of(context).padding.top,
      20,
      12,
    ),
    decoration: BoxDecoration(
      color: QC.surface,
      border: Border(bottom: BorderSide(color: QC.border)),
    ),
    child: Row(
      children: [
        Semantics(
          button: true,
          label: 'رجوع',
          child: QTap(
            radius: 12,
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: QC.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: QC.border),
              ),
              alignment: Alignment.center,
              child: QIcon(QI.back, size: 20, color: QC.text),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: QC.brownDark,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const QCross(size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('بريدك', style: QT.kufi(16, w: FontWeight.w800)),
              const SizedBox(height: 1),
              Text(
                'فريق قوتي · بيرد خلال ٢٤ ساعة',
                style: QT.plex(12, w: FontWeight.w600, c: QC.green),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _privacyNote() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: QC.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: QC.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        QIcon.raw(_lock, size: 13, color: QC.muted),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'أسئلتك وردودها بتظهر ليك انت بس',
            textAlign: TextAlign.center,
            style: QT.plex(11.5, c: QC.muted),
          ),
        ),
      ],
    ),
  );

  Widget _datePill(String t) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      color: QC.adapt(const Color(0xFFEFE5D6)),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      t,
      style: QT.plex(11.5, w: FontWeight.w700, c: QC.muted),
    ),
  );

  /// User bubble: brown, on the left (flex-end in RTL), small bottom-left corner.
  Widget _mine(String text, String time, {bool delivered = true}) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: FractionallySizedBox(
      widthFactor: 0.78,
      alignment: AlignmentDirectional.centerEnd,
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          decoration: BoxDecoration(
            color: QC.brown,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomRight: Radius.circular(20),
              bottomLeft: Radius.circular(6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text, style: QT.plex(14, c: QC.white, h: 1.65)),
              const SizedBox(height: 4),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      time,
                      style: QT.plex(10.5, c: const Color(0xB3FFFFFF)),
                    ),
                    if (delivered) ...[
                      const SizedBox(width: 4),
                      QIcon.raw(_check, size: 12, color: QC.gold, stroke: 2.6),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// Team bubble: white, on the right, with optional cross avatar.
  Widget _theirs({bool avatar = false, required List<Widget> children}) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      avatar
          ? Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: QC.brownDark,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const QCross(size: 18),
            )
          : const SizedBox(width: 32),
      const SizedBox(width: 8),
      Builder(
        builder: (ctx) => ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: (MediaQuery.of(ctx).size.width - 32) * 0.78,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            decoration: BoxDecoration(
              color: QC.surface,
              border: Border.all(color: QC.border),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomRight: Radius.circular(6),
                bottomLeft: Radius.circular(20),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: children,
            ),
          ),
        ),
      ),
    ],
  );

  /// `answer_reference` (e.g. a verse reference) in the design's quote style.
  Widget _reference(String ref) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: QC.tan,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Stack(
      children: [
        Positioned(
          top: 0,
          bottom: 0,
          right: 0,
          width: 3,
          child: ColoredBox(color: QC.gold),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 13, 8),
          child: Text(
            ref,
            style: QT.plex(12.5, w: FontWeight.w700, c: QC.brown, h: 1.6),
          ),
        ),
      ],
    ),
  );

  Widget _composer(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(
      16,
      10,
      16,
      10 + MediaQuery.of(context).padding.bottom.clamp(16, 40).toDouble(),
    ),
    decoration: BoxDecoration(
      color: QC.surface,
      border: Border(top: BorderSide(color: QC.border)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: QC.bg,
              borderRadius: BorderRadius.circular(23),
              border: Border.all(color: QC.border, width: 1.5),
            ),
            alignment: Alignment.center,
            child: TextField(
              controller: _ctrl,
              onSubmitted: (_) => _send(),
              textInputAction: TextInputAction.send,
              style: QT.plex(14.5),
              cursorColor: QC.brown,
              decoration: InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: 'اكتب سؤال جديد...',
                hintStyle: QT.plex(14.5, c: QC.faint),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          label: 'إرسال',
          child: GestureDetector(
            onTap: _send,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: QC.brown,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: _sending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: QC.white,
                      ),
                    )
                  : const QIcon(QI.send, size: 20, color: QC.white, stroke: 2),
            ),
          ),
        ),
      ],
    ),
  );
}
