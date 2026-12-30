import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/services/app_config.dart';
import '../../data/services/app_update.dart';
import '../design/q_kit.dart';

const _download = '<path d="M12 4v11M7 10l5 5 5-5M5 20h14"/>';
const _playStore =
    'https://play.google.com/store/apps/details?id=com.petra.margergesassiut';

/// Shows the update the server asked for over the whole app:
/// required → a page that blocks everything until the user updates;
/// optional → a card on top with «حدّث» / «بعدين».
class UpdateGate extends StatelessWidget {
  final Widget child;
  const UpdateGate({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AppUpdate?>(
    valueListenable: AppConfig.update,
    builder: (context, u, _) {
      if (u == null) return child;
      if (u.required) {
        return Stack(
          children: [
            ExcludeSemantics(child: IgnorePointer(child: child)),
            Positioned.fill(child: UpdateRequiredPage(update: u)),
          ],
        );
      }
      return Stack(
        children: [
          child,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(child: _OptionalCard(update: u)),
          ),
        ],
      );
    },
  );
}

/// The store page for this platform, or null when none is set.
String? _storeUrl(AppUpdate u) =>
    u.storeUrl ?? (AppConfig.platform == 'android' ? _playStore : null);

Future<void> _openStore(BuildContext context, AppUpdate u) async {
  final url = _storeUrl(u);
  final ok =
      url != null &&
      await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      ).catchError((_) => false);
  if (!ok && context.mounted) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('افتح المتجر وحدّث «قوتي» من هناك')),
    );
  }
}

/// «لازم تحدّث»: nothing else can be used.
class UpdateRequiredPage extends StatelessWidget {
  final AppUpdate update;
  const UpdateRequiredPage({super.key, required this.update});

  @override
  Widget build(BuildContext context) {
    final store = AppConfig.platform == 'ios' ? 'App Store' : 'Google Play';
    return Material(
      color: QC.bg,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: Image.asset(
                    'assets/images/app_icon.png',
                    width: 104,
                    height: 104,
                    errorBuilder: (_, _, _) => QIconBox(
                      icon: _download,
                      size: 104,
                      iconSize: 48,
                      bg: QC.tan,
                      fg: QC.brown,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Text(
                'فيه إصدار جديد من قوتي',
                textAlign: TextAlign.center,
                style: QT.kufi(22, w: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Text(
                update.message ??
                    'الإصدار ده مابقاش شغال. حدّث التطبيق عشان تكمّل، وكل اللي حفظته هيفضل زي ما هو.',
                textAlign: TextAlign.center,
                style: QT.plex(15, c: QC.muted).copyWith(height: 1.7),
              ),
              if (AppConfig.version != null) ...[
                const SizedBox(height: 14),
                Center(
                  child: QPill(
                    update.latestVersion == null
                        ? 'إصدارك ${AppConfig.version}'
                        : 'إصدارك ${AppConfig.version} · الجديد ${update.latestVersion}',
                    fontSize: 12.5,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              QButton(
                label: 'حدّث من $store',
                leadingIcon: _download,
                height: 54,
                onTap: () => _openStore(context, update),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionalCard extends StatelessWidget {
  final AppUpdate update;
  const _OptionalCard({required this.update});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
    child: Material(
      color: QC.surface,
      elevation: 6,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                QIconBox(
                  icon: _download,
                  size: 40,
                  iconSize: 20,
                  bg: QC.tan,
                  fg: QC.brown,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        update.latestVersion == null
                            ? 'فيه إصدار جديد'
                            : 'فيه إصدار جديد (${update.latestVersion})',
                        style: QT.plex(15, w: FontWeight.w700),
                      ),
                      Text(
                        update.message ?? 'حدّث عشان توصلك آخر الإضافات',
                        style: QT.plex(12.5, c: QC.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: AppConfig.skipOptional,
                  child: Text(
                    'بعدين',
                    style: QT.plex(14, w: FontWeight.w700, c: QC.muted),
                  ),
                ),
                TextButton(
                  onPressed: () => _openStore(context, update),
                  child: Text(
                    'حدّث',
                    style: QT.plex(14, w: FontWeight.w800, c: QC.brown),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
