import 'dart:async';

import 'package:flutter/widgets.dart';

/// Completes when the page in [context] has finished sliding in (at once if
/// it isn't animating). Heavy parts of a page can wait for this, so the
/// opening animation stays smooth and the tap responds right away.
Future<void> routeOpened(BuildContext context) {
  final a = ModalRoute.of(context)?.animation;
  if (a == null || a.isCompleted || a.isDismissed) return Future.value();
  final done = Completer<void>();
  void listener(AnimationStatus s) {
    if (s.isAnimating) return;
    a.removeStatusListener(listener);
    if (!done.isCompleted) done.complete();
  }

  a.addStatusListener(listener);
  return done.future;
}
