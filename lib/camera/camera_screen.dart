import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'crop_select_screen.dart';
import '../models/exam_session_model.dart';

class CameraScreen extends StatefulWidget {
  final CameraDescription camera;
  final ExamSession examSession;
  
  const CameraScreen({
    super.key, 
    required this.camera,
    required this.examSession,
  });

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  late CameraController _controller;
  late Future<void> _initFuture;

  @override
  void initState() {
    super.initState();
    _controller = CameraController(
      widget.camera,
      ResolutionPreset.high,
      enableAudio: false,
    );
    _initFuture = _controller.initialize().then((_) {
      // Disable flash
      _controller.setFlashMode(FlashMode.off);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _capture() async {
    await _initFuture;

    final XFile file = await _controller.takePicture();

    // Load image into RAM
    final Uint8List imageBytes = await file.readAsBytes();

    // Delete the file immediately
    await File(file.path).delete();

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DualCropScreen(
          imageBytes: imageBytes,
          examSession: widget.examSession,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder(
        future: _initFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return Stack(
              children: [
                // Full screen camera preview
                Positioned.fill(
                  child: CameraPreview(_controller),
                ),
                
                // Darkened overlay outside the guide area
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      double w = constraints.maxWidth * 0.7;
                      double h = constraints.maxHeight * 0.85;
                      double left = (constraints.maxWidth - w) / 2;
                      double top = (constraints.maxHeight - h) / 2;

                      return CustomPaint(
                        painter: OverlayPainter(
                          left: left,
                          top: top,
                          width: w,
                          height: h,
                        ),
                      );
                    },
                  ),
                ),
                
                // Guide corners
                Align(
                  alignment: Alignment.center,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      double w = constraints.maxWidth * 0.7;
                      double h = constraints.maxHeight * 0.85;
                      double lineLength = 40;
                      double lineWidth = 4;

                      return Stack(
                        children: [
                          // Top-left corner
                          Positioned(
                            left: (constraints.maxWidth - w) / 2,
                            top: (constraints.maxHeight - h) / 2,
                            child: CustomPaint(
                              size: Size(lineLength, lineLength),
                              painter: CornerPainter(
                                corners: 'topLeft',
                                lineWidth: lineWidth,
                              ),
                            ),
                          ),
                          // Top-right corner
                          Positioned(
                            right: (constraints.maxWidth - w) / 2,
                            top: (constraints.maxHeight - h) / 2,
                            child: CustomPaint(
                              size: Size(lineLength, lineLength),
                              painter: CornerPainter(
                                corners: 'topRight',
                                lineWidth: lineWidth,
                              ),
                            ),
                          ),
                          // Bottom-left corner
                          Positioned(
                            left: (constraints.maxWidth - w) / 2,
                            bottom: (constraints.maxHeight - h) / 2,
                            child: CustomPaint(
                              size: Size(lineLength, lineLength),
                              painter: CornerPainter(
                                corners: 'bottomLeft',
                                lineWidth: lineWidth,
                              ),
                            ),
                          ),
                          // Bottom-right corner
                          Positioned(
                            right: (constraints.maxWidth - w) / 2,
                            bottom: (constraints.maxHeight - h) / 2,
                            child: CustomPaint(
                              size: Size(lineLength, lineLength),
                              painter: CornerPainter(
                                corners: 'bottomRight',
                                lineWidth: lineWidth,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                
                // Top instruction text
                Positioned(
                  top: 60,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Align document within the frame',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
                
                // Close button
                Positioned(
                  top: 50,
                  left: 20,
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 28),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            );
          }
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        },
      ),
      floatingActionButton: Container(
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 4),
        ),
        child: FloatingActionButton(
          onPressed: _capture,
          backgroundColor: Colors.white.withOpacity(0.3),
          elevation: 0,
          child: const Icon(
            Icons.camera_alt,
            color: Colors.white,
            size: 32,
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

// Overlay painter for darkened area outside guide
class OverlayPainter extends CustomPainter {
  final double left;
  final double top;
  final double width;
  final double height;

  OverlayPainter({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withOpacity(0.5)
      ..style = PaintingStyle.fill;

    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRect(Rect.fromLTWH(left, top, width, height))
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(OverlayPainter oldDelegate) => false;
}

// Custom painter for corner lines
class CornerPainter extends CustomPainter {
  final String corners;
  final double lineWidth;
  late final Paint _paint;

  CornerPainter({required this.corners, this.lineWidth = 4}) {
    _paint = Paint()
      ..color = Colors.white
      ..strokeWidth = lineWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
  }

  @override
  void paint(Canvas canvas, Size size) {
    switch (corners) {
      case 'topLeft':
        canvas.drawLine(Offset(0, 0), Offset(size.width, 0), _paint);
        canvas.drawLine(Offset(0, 0), Offset(0, size.height), _paint);
        break;
      case 'topRight':
        canvas.drawLine(Offset(size.width, 0), Offset(0, 0), _paint);
        canvas.drawLine(Offset(size.width, 0), Offset(size.width, size.height), _paint);
        break;
      case 'bottomLeft':
        canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height), _paint);
        canvas.drawLine(Offset(0, 0), Offset(0, size.height), _paint);
        break;
      case 'bottomRight':
        canvas.drawLine(Offset(size.width, size.height), Offset(0, size.height), _paint);
        canvas.drawLine(Offset(size.width, 0), Offset(size.width, size.height), _paint);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}