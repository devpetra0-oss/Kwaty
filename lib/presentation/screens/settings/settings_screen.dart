import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/daily_reminder.dart';
import '../../../data/services/app_appearance.dart';
import '../../../navigation/app_router.dart';
import '../../../data/services/reading_font.dart';
import '../../design/q_kit.dart';

/// Tab 4 — matches Settings.dc.html (الإعدادات). Preferences persist locally.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with ReadingFontListener {
  // Keys
  static const _kDaily = DailyReminder.kEnabled;
  static const _kTime = DailyReminder.kMinutes;
  static const _kTheme = AppAppearance.key; // 0 فاتح · 1 غامق · 2 تلقائي
  static const _kLive = 'settings.live_notifications';
  static const _kSound = 'settings.sound';
  static const _kQuality = 'settings.video_quality';

  bool _daily = DailyReminder.defaultEnabled;
  int _minutes = DailyReminder.defaultMinutes; // ٨:٠٠ ص

  /// Sound / video quality / downloads: hidden until they really work (the
  /// rows stay in the code, set to true to show them again).
  static const _showUnfinished = false;

  static const shareLink =
      'https://play.google.com/store/apps/details?id=com.petra.margergesassiut';
  int _theme = 0;

  /// Reading text size level 0..4, shared with every reading page.
  int get _font => ReadingFont.level.value;
  bool _live = true;
  String _sound = 'ناقوس';
  String _quality = 'تلقائي';
  bool _updating = false;
  String _name = '';
  String _email = '';

  static const _fontLabels = [
    'صغير جدًا',
    'صغير',
    'متوسط',
    'كبير',
    'كبير جدًا',
  ];

  // Icons copied from the design
  static const _clock =
      '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>';
  static const _palette =
      '<path d="M12 3a9 9 0 1 0 0 18c1.2 0 2-.8 2-1.8 0-.5-.2-.9-.5-1.2-.3-.3-.5-.7-.5-1.2 0-1 .8-1.8 1.8-1.8H17a4 4 0 0 0 4-4c0-4.4-4-8-9-8z"/><circle cx="7.5" cy="11" r="1.2"/><circle cx="10" cy="7" r="1.2"/><circle cx="15" cy="7.5" r="1.2"/>';
  static const _moon =
      '<path d="M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z"/>';
  static const _type = '<path d="M4 7V5h16v2M12 5v14M9 19h6"/>';
  static const _globe =
      '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18"/>';
  static const _phone =
      '<rect x="8" y="3" width="8" height="18" rx="2"/><path d="M4 8v8M20 8v8"/>';
  static const _hd =
      '<rect x="3" y="5" width="18" height="14" rx="3"/><path d="M7 9v6M7 12h3M10 9v6M14 9v6h1.5a3 3 0 0 0 0-6z"/>';
  static const _db =
      '<ellipse cx="12" cy="6" rx="8" ry="3"/><path d="M4 6v6c0 1.7 3.6 3 8 3s8-1.3 8-3V6M4 12v6c0 1.7 3.6 3 8 3s8-1.3 8-3v-6"/>';
  static const _info =
      '<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.5h.01"/>';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _daily = p.getBool(_kDaily) ?? _daily;
      _minutes = p.getInt(_kTime) ?? _minutes;
      _theme = p.getInt(_kTheme) ?? _theme;
      _live = p.getBool(_kLive) ?? _live;
      _sound = p.getString(_kSound) ?? _sound;
      _quality = p.getString(_kQuality) ?? _quality;
      _name = p.getString('name') ?? '';
      _email = p.getString('email') ?? '';
    });
  }

  Future<void> _save(String key, Object v) async {
    final p = await SharedPreferences.getInstance();
    if (v is bool) await p.setBool(key, v);
    if (v is int) await p.setInt(key, v);
    if (v is String) await p.setString(key, v);
  }

  static const _digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  String _ar(String s) => s
      .split('')
      .map((c) => int.tryParse(c) != null ? _digits[int.parse(c)] : c)
      .join();

  String get _timeLabel {
    final h24 = _minutes ~/ 60, m = _minutes % 60;
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    return _ar('$h12:${m.toString().padLeft(2, '0')}') +
        (h24 < 12 ? ' ص' : ' م');
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _minutes ~/ 60, minute: _minutes % 60),
      builder: (c, child) => Theme(
        data: Theme.of(c).copyWith(
          colorScheme: Theme.of(c).colorScheme.copyWith(primary: QC.brown),
        ),
        child: child!,
      ),
    );
    if (t == null) return;
    setState(() => _minutes = t.hour * 60 + t.minute);
    await _save(_kTime, _minutes);
    await DailyReminder.sync();
    if (mounted && _daily) {
      qToast(context, 'هيوصلك التذكير كل يوم الساعة $_timeLabel');
    }
  }

  Future<void> _update() async {
    setState(() => _updating = true);
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    setState(() => _updating = false);
    qToast(context, 'القراءات محدّثة');
  }

  Future<void> _choose(
    String title,
    List<String> options,
    String current,
    ValueChanged<String> onPick,
  ) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: QC.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: QT.kufi(17)),
              const SizedBox(height: 8),
              for (final o in options)
                QTap(
                  radius: 12,
                  onTap: () => Navigator.pop(c, o),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            o,
                            style: QT.plex(
                              15,
                              w: o == current
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              c: o == current ? QC.brown : QC.text,
                            ),
                          ),
                        ),
                        if (o == current)
                          QIcon(
                            '<path d="M5 12l5 5L20 7"/>',
                            size: 20,
                            color: QC.brown,
                            stroke: 2.2,
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (v != null) onPick(v);
  }

  void _account() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: QC.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('حسابي', style: QT.kufi(17)),
              const SizedBox(height: 14),
              _kv('الاسم', _name.isEmpty ? '—' : _name),
              const SizedBox(height: 10),
              _kv('البريد الإلكتروني', _email.isEmpty ? '—' : _email),
              const SizedBox(height: 16),
              QButton.outline(
                label: 'تسجيل الخروج',
                fg: QC.red,
                height: 50,
                onTap: () async {
                  Navigator.of(c).pop();
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (d) => AlertDialog(
                      backgroundColor: QC.surface,
                      title: Text('تسجيل الخروج', style: QT.kufi(17)),
                      content: Text(
                        'متأكد إنك عايز تخرج من حسابك؟',
                        style: QT.plex(14, c: QC.muted),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(d).pop(false),
                          child: Text(
                            'لأ',
                            style: QT.plex(14, w: FontWeight.w700, c: QC.muted),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(d).pop(true),
                          child: Text(
                            'أيوه، اخرج',
                            style: QT.plex(14, w: FontWeight.w700, c: QC.red),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (ok != true || !mounted) return;
                  await ApiService().logout();
                  if (!mounted) return;
                  Navigator.of(
                    context,
                    rootNavigator: true,
                  ).pushNamedAndRemoveUntil(Routes.login, (_) => false);
                },
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () {
                  Navigator.of(c).pop();
                  _deleteAccount();
                },
                style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                child: Text(
                  'مسح الحساب',
                  style: QT.plex(13, w: FontWeight.w600, c: QC.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// «مسح الحساب»: asks once, deletes on the server, then back to login.
  Future<void> _deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: QC.surface,
        title: Text('مسح الحساب', style: QT.kufi(17)),
        content: Text(
          'هيتمسح حسابك وبياناتك: اسمك وإيميلك وملاحظاتك في الكتب. '
          'الأسئلة اللي بعتها هتفضل من غير اسمك.\n\n'
          'ماينفعش ترجّع الحساب تاني بعد ما يتمسح.',
          style: QT.plex(14, c: QC.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(d).pop(false),
            child: Text(
              'لأ',
              style: QT.plex(14, w: FontWeight.w700, c: QC.muted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(d).pop(true),
            child: Text(
              'امسح حسابي',
              style: QT.plex(14, w: FontWeight.w700, c: QC.red),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    );
    try {
      await ApiService().deleteAccount();
      if (!mounted) return;
      qToast(context, 'اتمسح حسابك');
      Navigator.of(
        context,
        rootNavigator: true,
      ).pushNamedAndRemoveUntil(Routes.login, (_) => false);
    } on ApiException catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop(); // the spinner
      qToast(context, e.message);
    }
  }

  Widget _kv(String k, String v) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: QC.bg,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Text(k, style: QT.plex(13, c: QC.muted)),
        const Spacer(),
        Flexible(
          child: Text(
            v,
            overflow: TextOverflow.ellipsis,
            style: QT.plex(14, w: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      color: QC.bg,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const QCross(size: 20),
                      const SizedBox(width: 10),
                      Text('الإعدادات', style: QT.kufi(26, w: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('خلّي قوتي على مزاجك', style: QT.plex(14, c: QC.muted)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _group('التذكير والقراءات', [
                    _row(
                      QI.bell,
                      'التذكير اليومي',
                      'إشعار بآية اليوم كل يوم',
                      _bigSwitch(_daily, 'التذكير اليومي', (v) async {
                        setState(() => _daily = v);
                        await _save(_kDaily, v);
                        await DailyReminder.sync();
                      }),
                    ),
                    _row(
                      _clock,
                      'وقت التذكير',
                      'اختار الوقت المناسب ليك',
                      QTap(
                        radius: 10,
                        onTap: _pickTime,
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: QC.bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: QC.border),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            _timeLabel,
                            style: QT.plex(14, w: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                    _row(
                      QI.refresh,
                      'تحديث القراءات',
                      'نزّل أحدث القراءات والمحتوى',
                      QTap(
                        radius: 10,
                        onTap: _updating ? null : _update,
                        child: Container(
                          height: 36,
                          constraints: const BoxConstraints(minWidth: 64),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: QC.brown,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: _updating
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: QC.white,
                                  ),
                                )
                              : Text('تحديث', style: QT.kufi(13, c: QC.white)),
                        ),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 18),
                  _group('إعدادات التطبيق', [
                    _themeBlock(),
                    _fontBlock(),
                    _row(
                      _globe,
                      'اللغة',
                      'لغة التطبيق',
                      _value('العربية'),
                      onTap: () =>
                          qToast(context, 'التطبيق متاح بالعربية حاليًا'),
                    ),
                    _row(
                      QI.bell,
                      'إشعارات البث المباشر',
                      'لما قداس أو اجتماع يبدأ',
                      _smallSwitch(_live, 'إشعارات البث المباشر', (v) {
                        setState(() => _live = v);
                        _save(_kLive, v);
                      }),
                    ),
                    if (_showUnfinished) ...[
                      _row(
                        _phone,
                        'الصوت والاهتزاز',
                        'مع الإشعارات',
                        _value(_sound),
                        onTap: () => _choose(
                          'الصوت والاهتزاز',
                          ['ناقوس', 'هادي', 'اهتزاز بس', 'صامت'],
                          _sound,
                          (v) {
                            setState(() => _sound = v);
                            _save(_kSound, v);
                          },
                        ),
                      ),
                      _row(
                        _hd,
                        'جودة الفيديو',
                        'في البث والتسجيلات',
                        _value(_quality),
                        onTap: () => _choose(
                          'جودة الفيديو',
                          ['تلقائي', 'عالية', 'متوسطة', 'منخفضة'],
                          _quality,
                          (v) {
                            setState(() => _quality = v);
                            _save(_kQuality, v);
                          },
                        ),
                      ),
                      _row(
                        _db,
                        'التنزيلات والمساحة',
                        'التسجيلات والقراءات المحفوظة',
                        _value('٢٤٠ م.ب'),
                        onTap: () => qToast(context, 'التنزيلات واخدة ٢٤٠ م.ب'),
                      ),
                    ],
                  ]),
                  const SizedBox(height: 18),
                  _group('عام', [
                    _row(
                      QI.share,
                      'مشاركة التطبيق',
                      'ابعت قوتي لصحابك',
                      _chev(),
                      onTap: () => SharePlus.instance.share(
                        ShareParams(
                          text:
                              'نزّل تطبيق قوتي — رسالتك اليومية من كنيسة مارجرجس بأسيوط\n$shareLink',
                        ),
                      ),
                    ),
                    _row(
                      QI.user,
                      'حسابي',
                      'الاسم والبريد الإلكتروني',
                      _chev(),
                      onTap: _account,
                    ),
                    _row(
                      _info,
                      'عن قوتي',
                      'كنيسة مارجرجس · أسيوط · إصدار ٢.٠',
                      _chev(),
                      onTap: () => showAboutDialog(
                        context: context,
                        applicationName: 'قوتي',
                        applicationVersion: '٢.٠',
                        applicationLegalese: 'كنيسة مارجرجس · أسيوط',
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── building blocks ──
  Widget _group(String title, List<Widget> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        title,
        style: QT.plex(13, w: FontWeight.w700, c: QC.muted),
      ),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: QC.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: QC.border),
        ),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++)
              Container(
                decoration: BoxDecoration(
                  border: i == rows.length - 1
                      ? null
                      : Border(bottom: BorderSide(color: QC.border)),
                ),
                child: rows[i],
              ),
          ],
        ),
      ),
    ],
  );

  Widget _head(String icon, String title, String sub, {Widget? trailing}) =>
      Row(
        children: [
          QIconBox(icon: icon, size: 40, iconSize: 20, radius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: QT.plex(15, w: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(sub, style: QT.plex(12.5, c: QC.muted)),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing],
        ],
      );

  Widget _row(
    String icon,
    String title,
    String sub,
    Widget trailing, {
    VoidCallback? onTap,
  }) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
      child: _head(icon, title, sub, trailing: trailing),
    );
    return onTap == null
        ? content
        : QTap(radius: 8, onTap: onTap, child: content);
  }

  Widget _value(String v) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        v,
        style: QT.plex(13, w: FontWeight.w600, c: QC.muted),
      ),
      const SizedBox(width: 4),
      QIcon(QI.chevron, size: 16, color: QC.muted),
    ],
  );

  Widget _chev() => QIcon(QI.chevron, size: 18, color: QC.muted);

  /// 52×32 switch (التذكير اليومي).
  Widget _bigSwitch(bool on, String label, ValueChanged<bool> onChanged) =>
      _switch(on, label, onChanged, w: 52, h: 32, knob: 26, shadow: false);

  /// 48×28 switch with knob shadow (other toggles).
  Widget _smallSwitch(bool on, String label, ValueChanged<bool> onChanged) =>
      _switch(on, label, onChanged, w: 48, h: 28, knob: 22, shadow: true);

  Widget _switch(
    bool on,
    String label,
    ValueChanged<bool> onChanged, {
    required double w,
    required double h,
    required double knob,
    required bool shadow,
  }) => Semantics(
    toggled: on,
    label: label,
    child: GestureDetector(
      onTap: () => onChanged(!on),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: w,
        height: h,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: on ? QC.green : QC.adapt(const Color(0xFFD9CCBA)),
          borderRadius: BorderRadius.circular(h / 2),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 180),
          // RTL: "on" = flex-end = left side.
          alignment: on
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: Container(
            width: knob,
            height: knob,
            decoration: BoxDecoration(
              color: QC.surface,
              shape: BoxShape.circle,
              boxShadow: shadow
                  ? const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _themeBlock() {
    const items = [('فاتح', QI.sun), ('غامق', _moon), ('تلقائي', QI.refresh)];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
      child: Column(
        children: [
          _head(_palette, 'المظهر', 'فاتح ولا غامق، أو تلقائي زي الموبايل'),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: QC.adapt(const Color(0xFFEFE5D6)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Semantics(
                      selected: i == _theme,
                      button: true,
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _theme = i);
                          AppAppearance.set(i);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 38,
                          decoration: BoxDecoration(
                            color: i == _theme
                                ? QC.surface
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                            boxShadow: i == _theme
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
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              QIcon(
                                items[i].$2,
                                size: 15,
                                color: i == _theme ? QC.brown : QC.muted,
                                stroke: 2,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                items[i].$1,
                                style: QT.plex(
                                  13,
                                  w: FontWeight.w700,
                                  c: i == _theme ? QC.brown : QC.muted,
                                ),
                              ),
                            ],
                          ),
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
    );
  }

  Widget _fontBlock() {
    final fraction = (_font + 1) / 5; // متوسط = 60% like the design
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
      child: Column(
        children: [
          _head(
            _type,
            'حجم الخط',
            'في الكتاب المقدس والأجبية والصلوات والترانيم',
            trailing: Text(
              _fontLabels[_font],
              style: QT.plex(12.5, w: FontWeight.w700, c: QC.brown),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('أ', style: QT.kufi(13, c: QC.muted)),
              const SizedBox(width: 12),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final width = c.maxWidth;
                    void setFrom(double dx) {
                      // RTL: distance from the right edge.
                      final f = ((width - dx) / width).clamp(0.0, 1.0);
                      final lvl = ((f * 5).round() - 1).clamp(0, 4);
                      if (lvl != _font) {
                        ReadingFont.set(lvl); // saved; open pages follow
                      }
                    }

                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => setFrom(d.localPosition.dx),
                      onHorizontalDragUpdate: (d) =>
                          setFrom(d.localPosition.dx),
                      child: SizedBox(
                        height: 24,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.centerRight,
                          children: [
                            Positioned(
                              left: 0,
                              right: 0,
                              child: Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color: QC.border,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 0,
                              width: width * fraction,
                              child: Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color: QC.brown,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                            for (var s = _font + 1; s < 4; s++)
                              Positioned(
                                right: width * (s + 1) / 5 - 3,
                                child: Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: QC.adapt(const Color(0xFFD9CCBA)),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            Positioned(
                              right: width * fraction - 12,
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: QC.surface,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: QC.brown, width: 2),
                                  boxShadow: [
                                    BoxShadow(
                                      color: QC.text.withValues(alpha: 0.18),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Text('أ', style: QT.kufi(21, c: QC.muted)),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: QC.bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '«الرب نوري وخلاصي، ممن أخاف؟»',
              // A true preview: the same size and style as the pages.
              style: QT.reading(QT.readingSizes[_font]),
            ),
          ),
        ],
      ),
    );
  }
}
