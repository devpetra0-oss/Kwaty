import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/app_config.dart';
import '../../../data/services/home_warmup.dart';
import '../../../data/services/session.dart';
import '../../../navigation/app_router.dart';
import 'christmas_snow.dart';
import 'christmas_splash.dart';

/// Splash: animated background + logo (Lottie), then the same destination
/// as before (/main when logged in, otherwise /login). It leaves only when
/// both the logo animation (+ a short hold) and the loading are done.
///
/// The logo must start from its first frame when it's actually on screen:
/// both files are loaded first (plain cream meanwhile, like the native
/// splash), the first frame is drawn before the clock starts, and a slow
/// frame pauses the animation instead of skipping ahead.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  static const _logoAsset = 'assets/lottie/qowati_logo.json';
  static const _bgAsset = 'assets/lottie/splash_background.json';

  /// The files embed their images at another resolution than they declare
  /// (logo pieces at 1.5×, the rays at 0.5×). The web player scales each
  /// image to its declared size, but Lottie for Flutter draws it at its
  /// pixel size, so the logo came out too big and cut, and the rays small
  /// and off-centre. Redraw each such image once at its declared size.
  static LottieComposition _atDeclaredSizes(LottieComposition c) {
    for (final a in c.images.values) {
      final img = a.loadedImage;
      if (img == null || (img.width == a.width && img.height == a.height)) {
        continue; // already right (or done before: the load is cached)
      }
      final rec = ui.PictureRecorder();
      Canvas(rec).drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromLTWH(0, 0, a.width.toDouble(), a.height.toDouble()),
        Paint()..filterQuality = FilterQuality.high,
      );
      final pic = rec.endRecording();
      a.loadedImage = pic.toImageSync(a.width, a.height);
      pic.dispose();
      img.dispose();
    }
    return c;
  }

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const _totalFrames = 240.0; // 4 s × 60 fps
  static const _holdAfterLogo = Duration(milliseconds: 800);

  /// The logo plays faster than its file (4 s → ~2.7 s); a feast's
  /// animation plays at its own speed.
  double get _speed => _feast == null ? 1.5 : 1.0;
  static const _cream = Color(0xFFFBEFD3);

  /// The active feast theme from the app config ('christmas'), or null for
  /// the usual look. Decided before anything is shown.
  String? _feast;

  // Christmas: the text's fade-in and the shooting star's twinkle.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  late final AnimationController _twinkle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  /// The longest step one frame may move the logo; a longer (janky) frame
  /// slows the animation down rather than skipping part of it.
  /// Normal frames, even on a slow phone (~10 fps), play in real time; only
  /// real hitches (first draw) are cut short.
  static const _maxStep = Duration(milliseconds: 100);

  // The logo's progress 0..1, moved by [_ticker] (never `forward()`).
  late final AnimationController _logo = AnimationController(vsync: this);
  Ticker? _ticker; // created when the logo starts
  Duration _last = Duration.zero;
  Duration _logoLength = const Duration(seconds: 4);

  LottieComposition? _logoComp;
  LottieComposition? _bgComp;
  List<ui.Image>? _snow; // Christmas: the snow's flake images
  bool _ready = false; // both files loaded (or failed)

  final _logoDone = Completer<void>();
  final _loaded = Completer<String>();

  bool _done = false;
  bool _navigated = false;

  double get _frame => _logo.value * _totalFrames;

  @override
  void initState() {
    super.initState();
    _prepare();
    _load();
    _navigate();
  }

  /// Loads both animations (with the logo's images decoded) before showing
  /// anything, then starts the logo once its first frame is on screen.
  Future<void> _prepare() async {
    Future<LottieComposition?> get(String asset) => AssetLottie(asset)
        .load()
        .then<LottieComposition?>(SplashScreen._atDeclaredSizes)
        .catchError((Object _) => null);
    // Which look: a feast theme from the app config, or the usual one.
    await AppConfig.load();
    if (!mounted) return;
    _feast = AppConfig.activeFeast;
    // A feast's look: its main animation in the logo's place (it drives the
    // timing). Christmas: the snow's flake images instead of a background.
    final christmas = _feast == 'christmas';
    final results = await Future.wait<Object?>([
      get(
        christmas ? ChristmasSplashView.familyAsset : SplashScreen._logoAsset,
      ),
      christmas ? ChristmasSnow.preload() : get(SplashScreen._bgAsset),
    ]);
    if (!mounted) return;
    _logoComp = results[0] as LottieComposition?;
    if (christmas) {
      _snow = results[1] as List<ui.Image>?;
    } else {
      _bgComp = results[1] as LottieComposition?;
    }
    if (_logoComp != null) _logoLength = _logoComp!.duration;
    setState(() => _ready = true);

    // Couldn't load the logo: don't keep the user on the splash.
    if (_logoComp == null) return _logoFinished();

    if (_reduceMotion) {
      _logo.value = 1;
      _intro.value = 1;
      return _logoFinished();
    }
    // Let frame 0 (and the background) be drawn and shown first, so the
    // first-frame cost doesn't eat the start of the animation.
    await SchedulerBinding.instance.endOfFrame;
    await SchedulerBinding.instance.endOfFrame;
    if (!mounted) return;
    (_ticker = createTicker(_tick)).start();
    // While the animation plays: prepare the home's icons and data, one
    // small piece per frame, so the move to the home doesn't stall.
    HomeWarmup.run().ignore();
    if (_feast != null) {
      _intro.forward();
      _twinkle.repeat();
    }
  }

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  void _tick(Duration elapsed) {
    var step = elapsed - _last;
    _last = elapsed;
    if (step > _maxStep) step = _maxStep;
    final v =
        _logo.value + step.inMicroseconds * _speed / _logoLength.inMicroseconds;
    if (v >= 1) {
      _logo.value = 1;
      _ticker?.stop();
      _logoFinished();
    } else {
      _logo.value = v;
    }
  }

  /// TEMPORARY: while the server's domain is down, open the home without
  /// logging in. Set back to false once the server works again.
  static const _skipLogin = false;

  /// The loading the splash always did: wait, read the session, pick where
  /// to go. Runs while the animation plays.
  Future<void> _load() async {
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;

    await Session.load();
    if (!mounted) return;

    if (Session.isLoggedIn) {
      // Refresh the profile in the background; a 401 sends the user to login.
      ApiService().me().ignore();
      _loaded.complete(Routes.main);
    } else if (_skipLogin) {
      _loaded.complete(Routes.main);
    } else {
      _loaded.complete(Routes.login);
    }
  }

  void _logoFinished() {
    if (!_logoDone.isCompleted) _logoDone.complete();
  }

  Future<void> _navigate() async {
    await _logoDone.future;
    // The hold counts from the logo's end, so slow loading doesn't add to it.
    final hold = Future.delayed(_holdAfterLogo);
    final route = await _loaded.future;
    if (!mounted) return;
    setState(() => _done = true); // «أهلاً بيك»
    await hold;
    if (!mounted || _navigated) return;
    // The snow keeps falling through the fade (freezing it first felt like
    // a glitch).
    _navigated = true;
    Navigator.of(context).pushReplacement(_fadeTo(route));
  }

  /// The app's own page for [name] (same as pushReplacementNamed), with a
  /// 700 ms fade instead of the default transition.
  Route<void> _fadeTo(String name) {
    final settings = RouteSettings(name: name);
    final page = AppRouter.generateRoute(settings) as MaterialPageRoute;
    return PageRouteBuilder(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 700),
      pageBuilder: (context, a, b) => page.builder(context),
      transitionsBuilder: (context, a, b, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: child,
      ),
    );
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _logo.dispose();
    _intro.dispose();
    _twinkle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final reduceMotion = mq.disableAnimations;

    final centerY = size.height * 0.42;
    final logoSize = math.min(size.width * 0.78, 460.0);

    Widget centered(double s, Widget child) => Positioned(
      left: (size.width - s) / 2,
      top: centerY - s / 2,
      width: s,
      height: s,
      child: child,
    );

    if (_feast == 'christmas') {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light, // light status bar on dark brown
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: ChristmasSplashView.top,
            body: !_ready
                ? const SizedBox.expand()
                : ChristmasSplashView(
                    family: _logoComp,
                    snow: _snow,
                    progress: _logo,
                    intro: _intro,
                    twinkle: _twinkle,
                    done: _done,
                    reduceMotion: reduceMotion,
                  ),
          ),
        ),
      );
    }

    final textStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      color: const Color(0xFF8A6234),
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _cream,
        body: !_ready
            // Same cream as the native splash while the files load.
            ? const SizedBox.expand()
            : Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Animated background (paper + turning rays + breathing
                  //    glow + gold specks), a seamless 16 s loop.
                  if (_bgComp != null)
                    Lottie(
                      composition: _bgComp,
                      fit: BoxFit.cover,
                      // Keeps the rays' centre over the logo (42% down).
                      alignment: const Alignment(0, -0.16),
                      repeat: !reduceMotion,
                      animate: !reduceMotion,
                      frameRate: FrameRate.max,
                    ),

                  // 2. The tile's shadow (fades in with the tile).
                  centered(
                    logoSize,
                    AnimatedBuilder(
                      animation: _logo,
                      builder: (context, _) {
                        final o = ((_frame - 10) / 30).clamp(0.0, 1.0);
                        final tile = logoSize * 0.8595;
                        return Center(
                          child: Opacity(
                            opacity: o,
                            child: Container(
                              width: tile * 0.96,
                              height: tile * 0.96,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  tile * 0.26,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x4D6E3705),
                                    blurRadius: 60,
                                    offset: Offset(0, 26),
                                  ),
                                  BoxShadow(
                                    color: Color(0x2E6E3705),
                                    blurRadius: 18,
                                    offset: Offset(0, 6),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // 3. The animated logo (plays once).
                  if (_logoComp != null)
                    centered(
                      logoSize,
                      Lottie(
                        composition: _logoComp,
                        controller: _logo,
                        frameRate: FrameRate.max,
                        fit: BoxFit.contain,
                      ),
                    ),

                  // 4. Loading bar + text.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom:
                        math.max(size.height * 0.07, 40) + mq.padding.bottom,
                    child: AnimatedBuilder(
                      animation: _logo,
                      builder: (context, _) {
                        final show = _done || _frame > 80;
                        final progress = _done
                            ? 1.0
                            : ((_frame - 80) / 150).clamp(0.0, 1.0);
                        return AnimatedOpacity(
                          opacity: show ? 1 : 0,
                          duration: const Duration(milliseconds: 800),
                          curve: Curves.easeOut,
                          child: AnimatedSlide(
                            offset: show ? Offset.zero : const Offset(0, 0.3),
                            duration: const Duration(milliseconds: 800),
                            curve: Curves.easeOut,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _LoadingBar(
                                  width: math.min(180, size.width * 0.4),
                                  progress: progress,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _done ? 'أهلاً بيك' : 'جاري التحميل…',
                                  style: textStyle,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _LoadingBar extends StatelessWidget {
  const _LoadingBar({required this.width, required this.progress});

  final double width;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0x29784614)),
            // Fills from right to left.
            FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: progress,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [Color(0xFF4F8201), Color(0xFF9FCF4A)],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
