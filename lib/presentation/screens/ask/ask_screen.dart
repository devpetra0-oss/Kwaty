import 'package:flutter/material.dart';
import '../../../data/models/question.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/seen_answers.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import '../verse/verse_screen.dart' show toArabicDigits;

/// Ask.dc.html — سؤالك (POST /questions, GET /questions/quota)
class AskScreen extends StatefulWidget {
  const AskScreen({super.key});

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final _api = ApiService();
  final _ctrl = TextEditingController();
  bool _sending = false;
  QuestionQuota? _quota;
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final results = await Future.wait([
        _api.questionQuota(),
        _api.questions(answered: true),
      ]);
      final unread = await SeenAnswers.unreadCount(
        results[1] as List<Question>,
      );
      if (!mounted) return;
      setState(() {
        _quota = results[0] as QuestionQuota;
        _unread = unread;
      });
    } on ApiException {
      // Form still works; the server will report problems on send.
    }
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) {
      qToast(context, 'اكتب سؤالك الأول');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    try {
      await _api.askQuestion(text);
      if (!mounted) return;
      _ctrl.clear();
      qToast(context, 'سؤالك وصل، وهيوصلك الرد في بريدك');
      _refresh();
    } on ApiException catch (e) {
      if (mounted) qToast(context, e.field('body') ?? e.message);
      _refresh();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openInbox() async {
    await Navigator.of(context).pushNamed(Routes.inbox);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return QPage(
      child: Column(
        children: [
          const QHeader(title: 'سؤالك'),
          Expanded(
            child: RefreshIndicator(
              color: QC.brown,
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  _form(),
                  const SizedBox(height: 16),
                  QListTile(
                    icon: QI.mail,
                    title: 'بريدك',
                    subtitle: 'الردود على أسئلتك ورسايلك',
                    badge: _unread > 0
                        ? QBadge(toArabicDigits('$_unread'))
                        : null,
                    onTap: _openInbox,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget? _quotaLine() {
    final q = _quota;
    if (q == null) return null;
    if (!q.acceptingQuestions) {
      return _note('استقبال الأسئلة متوقف دلوقتي، جرّب بعدين', QC.red);
    }
    final r = q.remaining;
    if (r == null) return null;
    if (r <= 0) {
      return _note(
        'خلّصت أسئلتك (${toArabicDigits('${q.limit}')} كل ${toArabicDigits('${q.periodMonths}')} شهور)',
        QC.red,
      );
    }
    return _note(
      'فاضل لك ${toArabicDigits('$r')} من ${toArabicDigits('${q.limit}')} أسئلة خلال ${toArabicDigits('${q.periodMonths}')} شهور',
      QC.muted,
    );
  }

  Widget _note(String t, Color c) => Text(
    t,
    style: QT.plex(13, w: FontWeight.w600, c: c),
  );

  Widget _form() {
    final canAsk = _quota?.canAsk ?? true;
    final quota = _quotaLine();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: QC.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: QC.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              QIconBox(
                icon: QI.chat,
                size: 48,
                iconSize: 24,
                radius: 14,
                bg: QC.green,
                fg: QC.white,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('سؤالك يهمنا', style: QT.kufi(17, w: FontWeight.w800)),
                    Text(
                      'اسأل أي سؤال، وهيوصلك الرد في بريدك',
                      style: QT.plex(13, c: QC.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text('اكتب سؤالك', style: QT.plex(14, w: FontWeight.w600)),
          const SizedBox(height: 14),
          Container(
            height: 140,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: QC.bg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: QC.border, width: 1.5),
            ),
            child: TextField(
              controller: _ctrl,
              enabled: canAsk,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: QT.plex(15),
              cursorColor: QC.brown,
              decoration: InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                hintText: 'إيه اللي في بالك؟',
                hintStyle: QT.plex(15, c: QC.faint),
              ),
            ),
          ),
          if (quota != null) ...[const SizedBox(height: 12), quota],
          const SizedBox(height: 14),
          Opacity(
            opacity: canAsk ? 1 : 0.5,
            child: QButton(
              label: 'إرسال',
              icon: QI.send,
              fontSize: 16,
              loading: _sending,
              onTap: canAsk ? _send : null,
            ),
          ),
        ],
      ),
    );
  }
}
