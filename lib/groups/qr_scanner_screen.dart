import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:moneymynd/constants.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen>
    with WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  bool _hasScanned = false;
  bool _torchEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _controller.stop();
    } else if (state == AppLifecycleState.resumed) {
      _controller.start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_hasScanned) return;
    final barcode = capture.barcodes.firstOrNull;
    final rawValue = barcode?.rawValue;
    if (rawValue == null || rawValue.isEmpty) return;

    setState(() => _hasScanned = true);
    _controller.stop();
    Navigator.of(context).pop(rawValue);
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final scanWindowSize = screenSize.width * 0.65;
    final scanWindowTop =
        (screenSize.height - scanWindowSize) / 2 - 40;

    final scanWindow = Rect.fromCenter(
      center: Offset(screenSize.width / 2, screenSize.height / 2 - 40),
      width: scanWindowSize,
      height: scanWindowSize,
    );

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ── Camera feed ──────────────────────────────────────────────
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
          ),

          // ── Dark overlay with cut-out ─────────────────────────────────
          ColorFiltered(
            colorFilter: ColorFilter.mode(
              Colors.black.withOpacity(0.6),
              BlendMode.srcOut,
            ),
            child: Stack(
              children: [
                Container(
                  color: Colors.transparent,
                ),
                Center(
                  child: Transform.translate(
                    offset: const Offset(0, -40),
                    child: Container(
                      width: scanWindowSize,
                      height: scanWindowSize,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Animated corner brackets ──────────────────────────────────
          Center(
            child: Transform.translate(
              offset: const Offset(0, -40),
              child: SizedBox(
                width: scanWindowSize,
                height: scanWindowSize,
                child: CustomPaint(
                  painter: _CornerBracketPainter(color: AppColors.primary),
                ),
              ),
            ),
          ),

          // ── Top bar ───────────────────────────────────────────────────
          SafeArea(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(null),
                  ),
                  const Text(
                    'Scan QR Code',
                    style: TextStyle(
                      color: Colors.white,
                      fontFamily: 'Montserrat_600',
                      fontSize: 16,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _torchEnabled
                          ? Icons.flashlight_on_rounded
                          : Icons.flashlight_off_rounded,
                      color: _torchEnabled
                          ? AppColors.primary
                          : Colors.white,
                    ),
                    onPressed: () async {
                      await _controller.toggleTorch();
                      setState(
                          () => _torchEnabled = !_torchEnabled);
                    },
                  ),
                ],
              ),
            ),
          ),

          // ── Instruction label ─────────────────────────────────────────
          Positioned(
            top: scanWindowTop + scanWindowSize + 32,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Text(
                  'Point your camera at the group QR code',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontFamily: 'Montserrat_400',
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'The code will be scanned automatically',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.5),
                    fontFamily: 'Montserrat_400',
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Corner bracket painter ────────────────────────────────────────────────────
class _CornerBracketPainter extends CustomPainter {
  final Color color;
  const _CornerBracketPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const cornerLength = 24.0;
    const radius = 12.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, cornerLength + radius)
        ..arcToPoint(Offset(radius, radius),
            radius: const Radius.circular(radius), clockwise: false)
        ..lineTo(cornerLength + radius, radius),
      paint,
    );

    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - cornerLength - radius, radius)
        ..lineTo(size.width - radius, radius)
        ..arcToPoint(Offset(size.width, radius + radius),
            radius: const Radius.circular(radius), clockwise: true)
        ..lineTo(size.width, cornerLength + radius + radius),
      paint,
    );

    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - cornerLength - radius)
        ..arcToPoint(Offset(radius, size.height - radius),
            radius: const Radius.circular(radius), clockwise: true)
        ..lineTo(cornerLength + radius, size.height - radius),
      paint,
    );

    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - cornerLength - radius, size.height - radius)
        ..lineTo(size.width - radius, size.height - radius)
        ..arcToPoint(
            Offset(size.width, size.height - radius - radius),
            radius: const Radius.circular(radius),
            clockwise: false)
        ..lineTo(size.width, size.height - cornerLength - radius - radius),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
