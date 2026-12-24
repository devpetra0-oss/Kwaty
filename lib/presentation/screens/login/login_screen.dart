import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/push_service.dart';
import '../../../data/services/social_auth.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import 'forgot_password_screen.dart';

/// Login.dc.html
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _lock =
      '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>';
  static const _calendar =
      '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>';
  static const _eyeOff =
      '<path d="M3 3l18 18"/><path d="M10.6 5.1A10.8 10.8 0 0 1 12 5c6.5 0 10 7 10 7a17.6 17.6 0 0 1-3.2 4.2M6.6 6.6C3.8 8.4 2 12 2 12s3.5 7 10 7a9.7 9.7 0 0 0 5.4-1.6"/><path d="M9.9 9.9a3 3 0 0 0 4.2 4.2"/>';

  final _api = ApiService();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _birthController = TextEditingController(); // shows the picked date
  DateTime? _birthDate; // optional
  bool _register = false; // starts on «دخول»; «اعمل حساب جديد» switches
  bool _showPassword = false;
  bool _isLoading = false;
  String? _socialLoading; // 'google' | 'apple' while that sign-in runs
  Map<String, String?> _errors = {};

  bool get _busy => _isLoading || _socialLoading != null;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _birthController.dispose();
    super.dispose();
  }

  static String _ar(int n) =>
      n.toString().split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();

  static const _months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', //
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  Future<void> _pickBirthDate() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final r = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 20, 1, 1),
      firstDate: DateTime(now.year - 100),
      lastDate: now,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      initialDatePickerMode: DatePickerMode.year, // pick the year first
      helpText: 'عيد ميلادك',
    );
    if (r == null || !mounted) return;
    setState(() {
      _birthDate = r;
      _birthController.text =
          '${_ar(r.day)} ${_months[r.month - 1]} ${_ar(r.year)}';
    });
  }

  void _clearBirthDate() => setState(() {
    _birthDate = null;
    _birthController.clear();
  });

  /// At least one letter (any language) and one digit (also Arabic ٠-٩).
  static bool _hasLetterAndDigit(String s) =>
      RegExp(r"\p{L}", unicode: true).hasMatch(s) &&
      RegExp(r"\p{N}", unicode: true).hasMatch(s);

  void _switchMode() => setState(() {
    _register = !_register;
    _errors = {};
  });

  Map<String, String?> _validate() {
    final e = <String, String?>{};
    final email = _emailController.text.trim();
    if (_register && _nameController.text.trim().isEmpty) {
      e['name'] = 'اكتب اسمك';
    }
    if (email.isEmpty) {
      e['email'] = 'اكتب إيميلك';
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      e['email'] = 'الإيميل مش صحيح';
    }
    final pass = _passwordController.text;
    if (pass.isEmpty) {
      e['password'] = 'اكتب الباسورد';
    } else if (_register && pass.length < 8) {
      e['password'] = 'لازم يكون ٨ حروف على الأقل';
    } else if (_register && !_hasLetterAndDigit(pass)) {
      e['password'] = 'لازم يكون فيه حرف ورقم على الأقل';
    }
    return e;
  }

  /// Google / Apple: the provider's sheet, then the server's session.
  Future<void> _social(String provider) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _socialLoading = provider;
      _errors = {};
    });
    try {
      final r = provider == 'apple'
          ? await SocialAuth.apple()
          : await SocialAuth.google();
      final token = await PushService.currentToken();
      await _api.socialLogin(
        idToken: r.idToken,
        name: r.name,
        deviceToken: token,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(Routes.main);
    } on SocialSignInCanceled {
      // Closed the sheet: nothing to say.
    } on ApiException catch (e) {
      await SocialAuth.signOut();
      if (mounted) qToast(context, e.field('id_token') ?? e.message);
    } catch (e) {
      debugPrint('Social sign-in ($provider) failed: $e');
      await SocialAuth.signOut();
      if (mounted) {
        qToast(
          context,
          provider == 'apple'
              ? 'مقدرناش ندخلك بحساب أبل، جرّب تاني'
              : 'مقدرناش ندخلك بحساب جوجل، جرّب تاني',
        );
      }
    } finally {
      if (mounted) setState(() => _socialLoading = null);
    }
  }

  Widget _orDivider() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Row(
      children: [
        Expanded(child: Divider(color: QC.border, height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('أو بالإيميل', style: QT.plex(13, c: QC.muted)),
        ),
        Expanded(child: Divider(color: QC.border, height: 1)),
      ],
    ),
  );

  Future<void> _submit() async {
    if (_socialLoading != null) return;
    final errors = _validate();
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    try {
      final token = await PushService.currentToken();
      if (_register) {
        await _api.register(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          birthDate: _birthDate,
          deviceToken: token,
        );
      } else {
        await _api.login(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          deviceToken: token,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(Routes.main);
    } on ApiException catch (e) {
      if (!mounted) return;
      final fields = <String, String?>{
        for (final f in const ['name', 'email', 'password', 'birth_date'])
          f: e.field(f),
      }..removeWhere((_, v) => v == null);
      setState(() => _errors = fields);
      // Show the summary only when no field explains it (e.g. no connection).
      if (fields.isEmpty) qToast(context, e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _forgotPassword() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ForgotPasswordScreen(initialEmail: _emailController.text.trim()),
      ),
    );
  }

  Widget _eyeButton() => Semantics(
    button: true,
    label: _showPassword ? 'إخفاء الباسورد' : 'إظهار الباسورد',
    child: GestureDetector(
      onTap: () => setState(() => _showPassword = !_showPassword),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 8, 12),
        child: QIcon.raw(
          _showPassword ? _eyeOff : QI.eye,
          size: 20,
          color: QC.muted,
        ),
      ),
    ),
  );

  Widget _modeSwitch() => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        _register ? 'عندك حساب؟' : 'أول مرة تستخدم قوتي؟',
        style: QT.plex(14, c: QC.muted),
      ),
      TextButton(
        onPressed: _busy ? null : _switchMode,
        style: TextButton.styleFrom(
          foregroundColor: QC.brown,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          minimumSize: const Size(0, 44),
        ),
        child: Text(
          _register ? 'سجّل دخول' : 'اعمل حساب جديد',
          style: QT.plex(14, w: FontWeight.w700, c: QC.brown),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: QC.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: IntrinsicHeight(
                child: AutofillGroup(
                  child: Column(
                    children: [
                      const _Hero(),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _register
                                  ? 'أهلاً بيك في قوتي'
                                  : 'أهلاً بيك تاني',
                              textAlign: TextAlign.center,
                              style: QT.kufi(24, w: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _register
                                  ? 'سجّل اسمك وإيميلك علشان توصلك رسالتك اليومية'
                                  : 'ادخل بحسابك وكمّل رحلتك',
                              textAlign: TextAlign.center,
                              style: QT.plex(14, c: QC.muted),
                            ),
                            const SizedBox(height: 20),
                            _SocialButton.google(
                              loading: _socialLoading == 'google',
                              onTap: _busy ? null : () => _social('google'),
                            ),
                            if (SocialAuth.appleAvailable) ...[
                              const SizedBox(height: 10),
                              _SocialButton.apple(
                                loading: _socialLoading == 'apple',
                                onTap: _busy ? null : () => _social('apple'),
                              ),
                            ],
                            _orDivider(),
                            if (_register) ...[
                              QField(
                                label: 'الاسم',
                                hint: 'اكتب اسمك',
                                icon: QI.user,
                                controller: _nameController,
                                keyboardType: TextInputType.name,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.name],
                                errorText: _errors['name'],
                              ),
                              const SizedBox(height: 16),
                            ],
                            QField(
                              label: 'البريد الإلكتروني',
                              hint: 'اكتب إيميلك',
                              icon: QI.at,
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textDirection: TextDirection.ltr,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              errorText: _errors['email'],
                            ),
                            const SizedBox(height: 16),
                            QField(
                              label: 'الباسورد',
                              hint: _register
                                  ? 'اختار باسورد'
                                  : 'اكتب الباسورد',
                              helperText: _register
                                  ? '٨ حروف على الأقل، فيها حرف ورقم'
                                  : null,
                              icon: _lock,
                              controller: _passwordController,
                              obscure: !_showPassword,
                              textDirection: TextDirection.ltr,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _submit(),
                              autofillHints: [
                                _register
                                    ? AutofillHints.newPassword
                                    : AutofillHints.password,
                              ],
                              suffix: _eyeButton(),
                              errorText: _errors['password'],
                            ),
                            if (!_register)
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: TextButton(
                                  onPressed: _busy ? null : _forgotPassword,
                                  style: TextButton.styleFrom(
                                    foregroundColor: QC.brown,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    minimumSize: const Size(0, 40),
                                  ),
                                  child: Text(
                                    'نسيت الباسورد؟',
                                    style: QT.plex(
                                      13,
                                      w: FontWeight.w600,
                                      c: QC.brown,
                                    ),
                                  ),
                                ),
                              ),
                            if (_register) ...[
                              const SizedBox(height: 16),
                              // Optional; tapping opens a date picker.
                              QField(
                                label: 'عيد الميلاد (اختياري)',
                                hint: 'اختار يوم ميلادك',
                                icon: _calendar,
                                controller: _birthController,
                                onTap: _isLoading ? () {} : _pickBirthDate,
                                errorText: _errors['birth_date'],
                                suffix: _birthDate == null
                                    ? null
                                    : Semantics(
                                        button: true,
                                        label: 'امسح عيد الميلاد',
                                        child: GestureDetector(
                                          onTap: _clearBirthDate,
                                          behavior: HitTestBehavior.opaque,
                                          child: Padding(
                                            padding: EdgeInsets.fromLTRB(
                                              0,
                                              12,
                                              4,
                                              12,
                                            ),
                                            child: QIcon(
                                              '<path d="M6 6l12 12M18 6L6 18"/>',
                                              size: 18,
                                              color: QC.muted,
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            QButton(
                              label: _register ? 'ابدأ رحلتك' : 'دخول',
                              icon: QI.chevron,
                              height: 54,
                              fontSize: 17,
                              loading: _isLoading,
                              onTap: _submit,
                            ),
                            const SizedBox(height: 4),
                            _modeSwitch(),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 26),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const QCross(size: 16),
                            const SizedBox(width: 8),
                            Text(
                              'كنيسة مارجرجس · أسيوط',
                              style: QT.plex(13, c: QC.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «كمّل بجوجل» (light, Google's colored G) / «كمّل بأبل» (black, or white
/// in dark mode, as Apple asks).
class _SocialButton extends StatelessWidget {
  final String label;
  final String svg;
  final bool dark; // Apple's solid button
  final bool loading;
  final VoidCallback? onTap;

  const _SocialButton.google({required this.loading, required this.onTap})
    : label = 'كمّل بحساب جوجل',
      svg = _googleG,
      dark = false;

  const _SocialButton.apple({required this.loading, required this.onTap})
    : label = 'كمّل بحساب أبل',
      svg = _appleLogo,
      dark = true;

  static const _googleG =
      '<svg viewBox="0 0 48 48" xmlns="http://www.w3.org/2000/svg">'
      '<path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/>'
      '<path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/>'
      '<path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/>'
      '<path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/>'
      '</svg>';

  static const _appleLogo =
      '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">'
      '<path fill="currentColor" d="M16.37 12.73c-.02-2.2 1.8-3.26 1.88-3.31-1.03-1.5-2.62-1.7-3.19-1.73-1.36-.14-2.65.8-3.34.8-.69 0-1.75-.78-2.88-.76-1.48.02-2.85.86-3.61 2.19-1.54 2.67-.39 6.62 1.11 8.79.73 1.06 1.6 2.25 2.75 2.21 1.1-.04 1.52-.71 2.85-.71 1.33 0 1.71.71 2.88.69 1.19-.02 1.94-1.08 2.67-2.14.84-1.23 1.19-2.42 1.21-2.48-.03-.01-2.31-.89-2.33-3.55zM14.2 6.27c.61-.74 1.02-1.76.91-2.78-.88.04-1.94.59-2.57 1.32-.56.65-1.06 1.69-.93 2.69.98.08 1.98-.5 2.59-1.23z"/>'
      '</svg>';

  @override
  Widget build(BuildContext context) {
    // Apple: black on light, white on dark.
    final bg = dark ? (QC.dark ? Colors.white : Colors.black) : QC.surface;
    final fg = dark ? (QC.dark ? Colors.black : Colors.white) : QC.text;
    return Semantics(
      button: true,
      label: label,
      child: Opacity(
        opacity: onTap == null && !loading ? 0.6 : 1,
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: dark ? null : Border.all(color: QC.border),
              ),
              alignment: Alignment.center,
              child: loading
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: dark ? fg : QC.brown,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SvgPicture.string(
                          svg,
                          width: 20,
                          height: 20,
                          colorFilter: dark
                              ? ColorFilter.mode(fg, BlendMode.srcIn)
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          label,
                          style: QT.plex(15, w: FontWeight.w700, c: fg),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  static const _svg = '''
<svg width="390" height="340" viewBox="0 0 390 340" xmlns="http://www.w3.org/2000/svg">
<defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F4E4C6"/><stop offset="1" stop-color="#FAF5EC"/></linearGradient></defs>
<rect width="390" height="340" fill="url(#sky)"/>
<line x1="195" y1="170" x2="-28.1" y2="110.2" stroke="#E9CF9F" stroke-width="1.4" opacity="0.55"/><line x1="195" y1="170" x2="-5.1" y2="55.0" stroke="#E9CF9F" stroke-width="1.4" opacity="0.55"/><line x1="195" y1="170" x2="31.7" y2="6.7" stroke="#E9CF9F" stroke-width="1.4" opacity="0.55"/><line x1="195" y1="170" x2="80.0" y2="-30.1" stroke="#E9CF9F" stroke-width="1.4" opacity="0.55"/><line x1="195" y1="170" x2="135.2" y2="-53.1" stroke="#E9CF9F" stroke-width="1.4" opacity="0.55"/><line x1="195" y1="170" x2="195.0" y2="-60.0" stroke="#E9CF9F" stroke-width="1.4" opacity="0.55"/><line x1="195" y1="170" x2="254.8" y2="-53.1" stroke="#E9CF9F" stroke-width="1.4" opacity="0.55"/><line x1="195" y1="170" x2="310.0" y2="-30.1" stroke="#E9CF9F" stroke-width="1.4" opacity="0.55"/><line x1="195" y1="170" x2="358.3" y2="6.7" stroke="#E9CF9F" stroke-width="1.4" opacity="0.55"/><line x1="195" y1="170" x2="395.1" y2="55.0" stroke="#E9CF9F" stroke-width="1.4" opacity="0.55"/><line x1="195" y1="170" x2="418.1" y2="110.2" stroke="#E9CF9F" stroke-width="1.4" opacity="0.55"/>
<circle cx="195" cy="170" r="118" fill="#F6E3C8" opacity="0.7"/>
<path d="M112 300 V168 A83 83 0 0 1 278 168 V300 Z" fill="#FFFDF8" stroke="#D4943A" stroke-width="2.5"/>
<path d="M126 300 V170 A69 69 0 0 1 264 170 V300" fill="none" stroke="#E9CF9F" stroke-width="1.5" stroke-dasharray="5 5"/>
<path d="M0 286 C 70 250, 140 300, 205 278 C 270 256, 330 270, 390 248 V340 H0 Z" fill="#B9D07E" opacity="0.55"/>
<path d="M0 306 C 90 280, 170 330, 250 300 C 310 280, 350 296, 390 284 V340 H0 Z" fill="#6E9A2E" opacity="0.55"/>
<path d="M0 324 C 120 306, 260 344, 390 316 V340 H0 Z" fill="#FAF5EC"/>
<path d="M300 236 c 10 -14 26 -16 34 -22 c -4 16 -16 26 -34 22 z" fill="#6E9A2E" opacity="0.8"/>
<path d="M312 230 c 14 -2 22 -14 24 -24" stroke="#4C7A1C" stroke-width="1.5" fill="none" opacity="0.8"/>
<path d="M70 250 c -8 -14 -22 -18 -30 -24 c 2 16 14 26 30 24 z" fill="#6E9A2E" opacity="0.7"/>
</svg>''';

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 340,
      width: double.infinity,
      child: Stack(
        children: [
          Positioned.fill(child: SvgPicture.string(_svg, fit: BoxFit.cover)),
          const Positioned(
            top: 34,
            left: 40,
            child: QCross(size: 22, opacity: 0.7),
          ),
          const Positioned(
            top: 70,
            right: 46,
            child: QCross(size: 16, opacity: 0.6),
          ),
          const Positioned(
            top: 120,
            right: 22,
            child: QCross(size: 12, opacity: 0.5),
          ),
          Positioned(
            top: 140,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF6E2A16).withValues(alpha: 0.18),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: Image.asset(
                    'assets/images/app_icon.png',
                    width: 130,
                    height: 130,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
