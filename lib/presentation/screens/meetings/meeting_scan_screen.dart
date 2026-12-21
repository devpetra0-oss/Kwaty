import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../data/services/meeting_store.dart';
import '../../../navigation/app_router.dart';
import '../../design/q_kit.dart';
import 'meetings_common.dart';

/// Camera to scan a meeting's QR → saves the meeting and opens it
/// (MeetingJoin). The QR is JSON ([MeetingShare]), so it works offline.
class MeetingScanScreen extends StatefulWidget {
  const MeetingScanScreen({super.key});
  @override
  State<MeetingScanScreen> createState() => _MeetingScanScreenState();
}

class _MeetingScanScreenState extends State<MeetingScanScreen> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _handling = false;
  String? _lastBad;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handling || !mounted) return;
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw == null) continue;
      final m = MeetingShare.decode(raw);
      if (m == null) {
        if (_lastBad != raw && mounted) {
          _lastBad = raw;
          qToast(context, 'الكود ده مش QR اجتماع من قوتي');
        }
        continue;
      }
      if (!mounted) return;
      _handling = true;
      final nav = Navigator.of(context);
      try {
        final saved = await MeetingsDb.saveJoined(m);
        await _controller.stop();
        nav.pushReplacementNamed(
          Routes.meetingJoin,
          arguments: {'id': saved.id},
        );
      } catch (_) {
        _handling = false;
        if (mounted) qToast(context, 'معرفناش نحفظ الاجتماع، جرّب تاني');
      }
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: QC.brownDeep,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => _message(
              error.errorCode == MobileScannerErrorCode.permissionDenied
                  ? 'محتاجين إذن الكاميرا علشان تمسح الـ QR.\nافتح الإعدادات واسمح للتطبيق يستخدم الكاميرا.'
                  : 'الكاميرا مش شغالة دلوقتي، جرّب تاني',
            ),
          ),
          // Frame
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: QC.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: QC.brownDeep.withValues(alpha: 0.55),
                    spreadRadius: 2000,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: top + 12,
            left: 20,
            right: 20,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'امسح QR الاجتماع',
                        style: QT.kufi(20, w: FontWeight.w800, c: QC.white),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'وجّه الكاميرا على الكود اللي معاه المنظّم',
                        style: QT.plex(13, c: QC.onBrownSoft),
                      ),
                    ],
                  ),
                ),
                QSquareButton(
                  icon: MI.close,
                  semantic: 'إغلاق',
                  background: Colors.transparent,
                  borderColor: QC.white.withValues(alpha: 0.4),
                  iconColor: QC.white,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 28,
            left: 0,
            right: 0,
            child: Center(
              child: ValueListenableBuilder(
                valueListenable: _controller,
                builder: (context, state, _) =>
                    state.torchState == TorchState.unavailable
                    ? const SizedBox.shrink()
                    : QTap(
                        radius: 999,
                        onTap: _controller.toggleTorch,
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          decoration: BoxDecoration(
                            color: QC.surface.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            state.torchState == TorchState.on
                                ? 'اطفي الفلاش'
                                : 'ولّع الفلاش',
                            style: QT.plex(14, w: FontWeight.w700, c: QC.white),
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _message(String text) => Container(
    color: QC.brownDeep,
    padding: const EdgeInsets.all(32),
    alignment: Alignment.center,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: QT.plex(15, c: QC.white, h: 1.8),
    ),
  );
}
