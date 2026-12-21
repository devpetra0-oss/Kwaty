import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../design/q_kit.dart';
import 'church_live_section.dart';

/// Tab 3 — matches Church.dc.html (كنيستنا).
class ChurchScreen extends StatefulWidget {
  const ChurchScreen({super.key});

  @override
  State<ChurchScreen> createState() => _ChurchScreenState();
}

class _ChurchScreenState extends State<ChurchScreen> {
  static const _pin =
      '<path d="M12 21s-7-6.2-7-11a7 7 0 0 1 14 0c0 4.8-7 11-7 11z"/><circle cx="12" cy="10" r="2.5"/>';
  static const _nav = '<path d="M3 11l18-8-8 18-2-8z"/>';
  static const _globe =
      '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18"/>';

  static const _mapSvg =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 350 150"><rect width="350" height="150" fill="#EFE6D6"/><path d="M-10 118 C 80 96, 150 132, 240 104 S 330 84, 360 92 L 360 150 L -10 150 Z" fill="#CFE0E3"/><rect x="18" y="14" width="70" height="44" rx="8" fill="#DCE6C8"/><rect x="250" y="20" width="84" height="38" rx="8" fill="#DCE6C8"/><path d="M0 72 H350" stroke="#FFFFFF" stroke-width="10"/><path d="M128 0 V150" stroke="#FFFFFF" stroke-width="10"/><path d="M0 30 L 350 50" stroke="#FFFFFF" stroke-width="6"/><path d="M230 0 L 205 150" stroke="#FFFFFF" stroke-width="6"/><path d="M60 72 L 175 72 L 175 46" stroke="#6E2A16" stroke-width="3.5" stroke-dasharray="7 5" fill="none" stroke-linecap="round"/><circle cx="60" cy="72" r="8" fill="#FFFFFF"/><circle cx="60" cy="72" r="5" fill="#2F6FD6"/><path d="M175 50 C 175 50 157 32 157 20 a18 18 0 0 1 36 0 C 193 32 175 50 175 50 Z" fill="#6E2A16"/><circle cx="175" cy="20" r="10" fill="#FFFFFF"/><path d="M175 13 V27 M168 20 H182" stroke="#6E2A16" stroke-width="3" stroke-linecap="round"/></svg>';

  /// The church on Google Maps.
  static const mapsUrl =
      'https://www.google.com/maps/place/%D9%83%D9%86%D9%8A%D8%B3%D8%A9+%D9%85%D8%A7%D8%B1%D8%AC%D8%B1%D8%AC%D8%B3+%D8%A7%D8%B3%D9%8A%D9%88%D8%B7%E2%80%AD/data=!4m2!3m1!1s0x14450bfa8d3dae47:0xbd591ab29958ba91';
  static const websiteUrl = 'https://www.margerges-church.com/';

  Future<void> _open(String url) async {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    ).catchError((Object _) => false);
    if (!ok && mounted) qToast(context, 'مقدرناش نفتح الرابط');
  }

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
                      Text('كنيستنا', style: QT.kufi(26, w: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'كنيسة مارجرجس · أسيوط',
                    style: QT.plex(14, c: QC.muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ChurchLiveSection(),
                  const SizedBox(height: 22),
                  const QSectionTitle('موقع كنيستنا'),
                  const SizedBox(height: 12),
                  _location(),
                  const SizedBox(height: 12),
                  QListTile(
                    icon: _globe,
                    title: 'الموقع الإلكتروني',
                    subtitle: 'الأخبار، المواعيد، والخدمات',
                    onTap: () => _open(websiteUrl),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── موقع كنيستنا ──
  Widget _location() => QCard(
    radius: 24,
    padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 150,
            child: Stack(
              children: [
                Positioned.fill(
                  child: SvgPicture.string(_mapSvg, fit: BoxFit.cover),
                ),
                Positioned.fill(
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(onTap: () => _open(mapsUrl)),
                  ),
                ),
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: QC.surface,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: QC.text.withValues(alpha: 0.12),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      'افتح على الخريطة',
                      style: QT.plex(12, w: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('كنيسة مارجرجس', style: QT.kufi(16, w: FontWeight.w800)),
              const SizedBox(height: 2),
              Row(
                children: [
                  QIcon(_pin, size: 14, color: QC.muted),
                  const SizedBox(width: 4),
                  Text(
                    'شارع الكنيسة، أسيوط',
                    style: QT.plex(12.5, c: QC.muted),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Expanded(
                flex: 14,
                child: QTap(
                  radius: 14,
                  onTap: () => _open(mapsUrl),
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: QC.brown,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const QIcon(_nav, size: 17, color: QC.white, stroke: 2),
                        const SizedBox(width: 6),
                        Text('الاتجاهات', style: QT.kufi(14, c: QC.white)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 10,
                child: _outlineAction(
                  'شارك',
                  QI.share,
                  () => SharePlus.instance.share(
                    ShareParams(text: 'كنيسة مارجرجس — أسيوط\n$mapsUrl'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _outlineAction(String label, String icon, VoidCallback onTap) => QTap(
    radius: 14,
    onTap: onTap,
    child: Container(
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: QC.border),
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          QIcon(icon, size: 17, color: QC.brown),
          const SizedBox(width: 6),
          Text(label, style: QT.plex(13.5, w: FontWeight.w700)),
        ],
      ),
    ),
  );
}
