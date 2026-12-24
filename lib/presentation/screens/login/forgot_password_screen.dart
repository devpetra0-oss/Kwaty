import 'package:flutter/material.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/push_service.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';

/// «نسيت الباسورد؟»: email → 6-digit code by email → new password.
/// A correct code logs the user in.
class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static const _lock =
      '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>';
  static const _key =
      '<circle cx="8" cy="15" r="4"/><path d="M10.8 12.2 20 3M16 7l3 3M14 9l2 2"/>';

  final _api = ApiService();
  late final _emailController = TextEditingController(
    text: widget.initialEmail,
  );
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _codeSent = false;
  bool _loading = false;
  bool _showPassword = false;
  Map<String, String?> _errors = {};

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String get _email => _emailController.text.trim();

  /// Arabic-Indic digits from an Arabic keyboard → 0-9.
  static String _digits(String s) => s.trim().replaceAllMapped(
    RegExp('[٠-٩]'),
    (m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
  );

  Future<void> _sendCode() async {
    final e = <String, String?>{};
    if (_email.isEmpty) {
      e['email'] = 'اكتب إيميلك';
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email)) {
      e['email'] = 'الإيميل مش صحيح';
    }
    setState(() => _errors = e);
    if (e.isNotEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      final message = await _api.forgotPassword(_email);
      if (!mounted) return;
      setState(() => _codeSent = true);
      qToast(context, message);
    } on ApiException catch (e) {
      if (!mounted) return;
      final f = e.field('email');
      if (f != null) {
        setState(() => _errors = {'email': f});
      } else {
        qToast(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reset() async {
    final code = _digits(_codeController.text);
    final pass = _passwordController.text;
    final e = <String, String?>{};
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      e['code'] = 'اكتب الكود اللي فيه ٦ أرقام';
    }
    if (pass.length < 8) {
      e['password'] = 'لازم يكون ٨ حروف على الأقل';
    } else if (!RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(pass) ||
        !RegExp(r'\d').hasMatch(pass)) {
      e['password'] = 'لازم يكون فيه حرف ورقم على الأقل';
    }
    setState(() => _errors = e);
    if (e.isNotEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      final token = await PushService.currentToken();
      await _api.resetPassword(
        email: _email,
        code: code,
        password: pass,
        deviceToken: token,
      );
      if (!mounted) return;
      qToast(context, 'غيّرنا الباسورد، أهلاً بيك تاني');
      Navigator.of(context).pushNamedAndRemoveUntil(Routes.main, (_) => false);
    } on ApiException catch (e) {
      if (!mounted) return;
      final fields = <String, String?>{
        'code': e.field('code'),
        'password': e.field('password'),
        'email': e.field('email'),
      }..removeWhere((_, v) => v == null);
      setState(() => _errors = fields);
      if (fields.isEmpty) qToast(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _eyeButton() => Semantics(
    button: true,
    label: _showPassword ? 'إخفاء الباسورد' : 'إظهار الباسورد',
    child: GestureDetector(
      onTap: () => setState(() => _showPassword = !_showPassword),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 8, 12),
        child: QIcon.raw(QI.eye, size: 20, color: QC.muted),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: QC.bg,
      appBar: AppBar(
        backgroundColor: QC.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: QC.text,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'نسيت الباسورد؟',
                textAlign: TextAlign.center,
                style: QT.kufi(24, w: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                _codeSent
                    ? 'بعتنا كود فيه ٦ أرقام على $_email\nاكتبه هنا واختار باسورد جديد'
                    : 'اكتب إيميلك وهنبعتلك كود تغيّر بيه الباسورد',
                textAlign: TextAlign.center,
                style: QT.plex(14, c: QC.muted),
              ),
              const SizedBox(height: 24),
              if (!_codeSent) ...[
                QField(
                  label: 'البريد الإلكتروني',
                  hint: 'اكتب إيميلك',
                  icon: QI.at,
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _sendCode(),
                  autofillHints: const [AutofillHints.email],
                  errorText: _errors['email'],
                ),
                const SizedBox(height: 20),
                QButton(
                  label: 'ابعت الكود',
                  icon: QI.chevron,
                  height: 54,
                  fontSize: 17,
                  loading: _loading,
                  onTap: _sendCode,
                ),
              ] else ...[
                QField(
                  label: 'الكود',
                  hint: 'الـ ٦ أرقام اللي في الإيميل',
                  icon: _key,
                  controller: _codeController,
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  errorText: _errors['code'],
                ),
                const SizedBox(height: 16),
                QField(
                  label: 'الباسورد الجديد',
                  hint: 'اختار باسورد جديد',
                  helperText: '٨ حروف على الأقل، فيها حرف ورقم',
                  icon: _lock,
                  controller: _passwordController,
                  obscure: !_showPassword,
                  textDirection: TextDirection.ltr,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _reset(),
                  autofillHints: const [AutofillHints.newPassword],
                  suffix: _eyeButton(),
                  errorText: _errors['password'],
                ),
                const SizedBox(height: 20),
                QButton(
                  label: 'غيّر الباسورد',
                  icon: QI.chevron,
                  height: 54,
                  fontSize: 17,
                  loading: _loading,
                  onTap: _reset,
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('الكود ماوصلش؟', style: QT.plex(14, c: QC.muted)),
                    TextButton(
                      onPressed: _loading ? null : _sendCode,
                      style: TextButton.styleFrom(
                        foregroundColor: QC.brown,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(0, 44),
                      ),
                      child: Text(
                        'ابعته تاني',
                        style: QT.plex(14, w: FontWeight.w700, c: QC.brown),
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() {
                          _codeSent = false;
                          _errors = {};
                          _codeController.clear();
                        }),
                  style: TextButton.styleFrom(
                    foregroundColor: QC.muted,
                    minimumSize: const Size(0, 44),
                  ),
                  child: Text('غيّر الإيميل', style: QT.plex(14, c: QC.muted)),
                ),
                const SizedBox(height: 8),
                Text(
                  'لو مش لاقي الإيميل، بص في الـ Spam',
                  textAlign: TextAlign.center,
                  style: QT.plex(12, c: QC.faint),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
