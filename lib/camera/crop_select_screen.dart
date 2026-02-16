import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import 'result_screen.dart';
import '../models/exam_session_model.dart';

class CropBox {
  Rect rect;
  final int id;
  double rotation; // in radians

  CropBox(this.rect, this.id, {this.rotation = 0.0});
}

enum DragMode {
  none,
  move,
  resizeTopLeft,
  resizeTopRight,
  resizeBottomLeft,
  resizeBottomRight,
  rotate,
}

class DualCropScreen extends StatefulWidget {
  final Uint8List imageBytes;
  final ExamSession examSession;
  
  const DualCropScreen({
    super.key, 
    required this.imageBytes,
    required this.examSession,
  });

  @override
  State<DualCropScreen> createState() => _DualCropScreenState();
}

class _DualCropScreenState extends State<DualCropScreen> {
  ui.Image? _uiImage;
  bool _loading = true;

  // Store boxes in normalized coordinates (0-1)
  final List<CropBox> boxes = [];

  int activeBox = -1;
  DragMode dragMode = DragMode.none;
  Offset? lastPos;

  // Store image rendering info
  Size? _renderedImageSize;
  Offset? _renderedImageOffset;

  // Target size in pixels for initial rectangles
  static const double targetWidth = 412.0;
  static const double targetHeight = 210.0;

  @override
  void initState() {
    super.initState();
    _loadUiImage();
  }

  Future<void> _loadUiImage() async {
    final codec = await ui.instantiateImageCodec(widget.imageBytes);
    final frame = await codec.getNextFrame();
    setState(() {
      _uiImage = frame.image;
      _loading = false;
      _initializeBoxes();
    });
  }

  void _initializeBoxes() {
    if (_uiImage == null) return;

    // Calculate normalized size based on target pixels
    final normalizedWidth = targetWidth / _uiImage!.width;
    final normalizedHeight = targetHeight / _uiImage!.height;

    // Create 5 boxes arranged in a grid
    final positions = [
      const Offset(0.05, 0.1), // Top-left
      const Offset(0.52, 0.1), // Top-right
      const Offset(0.05, 0.55), // Bottom-left
      const Offset(0.52, 0.55), // Bottom-right
      const Offset(0.285, 0.325), // Center
    ];

    for (int i = 0; i < 5; i++) {
      boxes.add(
        CropBox(
          Rect.fromLTWH(
            positions[i].dx,
            positions[i].dy,
            normalizedWidth.clamp(0.1, 0.9),
            normalizedHeight.clamp(0.1, 0.9),
          ),
          i + 1,
          rotation: 0.0,
        ),
      );
    }
  }

  void _calculateImageBounds(Size screenSize) {
    if (_uiImage == null) return;

    final imageSize = Size(
      _uiImage!.width.toDouble(),
      _uiImage!.height.toDouble(),
    );
    final fittedSize = _applyBoxFit(BoxFit.contain, imageSize, screenSize);

    _renderedImageSize = fittedSize;
    _renderedImageOffset = Offset(
      (screenSize.width - fittedSize.width) / 2,
      (screenSize.height - fittedSize.height) / 2,
    );
  }

  Rect _normalizedToScreen(Rect normalized) {
    if (_renderedImageSize == null || _renderedImageOffset == null) {
      return Rect.zero;
    }

    return Rect.fromLTWH(
      _renderedImageOffset!.dx + (normalized.left * _renderedImageSize!.width),
      _renderedImageOffset!.dy + (normalized.top * _renderedImageSize!.height),
      normalized.width * _renderedImageSize!.width,
      normalized.height * _renderedImageSize!.height,
    );
  }

  Offset _getBoxCenter(Rect screenRect) {
    return Offset(
      screenRect.left + screenRect.width / 2,
      screenRect.top + screenRect.height / 2,
    );
  }

  // Determine what part of the box is being touched
  DragMode _getDragMode(Rect screenRect, Offset position, double rotation) {
    const double handleSize = 50.0; // Increased for easier touch
    const double rotateHandleDistance = 70.0; // Increased distance

    final center = _getBoxCenter(screenRect);

    // Check for rotation handle (above the box, in rotated space)
    final rotateHandleOffset = Offset(0, -rotateHandleDistance);
    final rotatedHandleX =
        rotateHandleOffset.dx * math.cos(rotation) -
        rotateHandleOffset.dy * math.sin(rotation);
    final rotatedHandleY =
        rotateHandleOffset.dx * math.sin(rotation) +
        rotateHandleOffset.dy * math.cos(rotation);
    final rotateHandlePos = Offset(
      center.dx + rotatedHandleX,
      center.dy + rotatedHandleY,
    );

    if ((position - rotateHandlePos).distance < handleSize) {
      return DragMode.rotate;
    }

    // Transform position to box's local coordinate system
    final dx = position.dx - center.dx;
    final dy = position.dy - center.dy;
    final localX = dx * math.cos(-rotation) - dy * math.sin(-rotation);
    final localY = dx * math.sin(-rotation) + dy * math.cos(-rotation);

    // Get corner positions in local space
    final halfWidth = screenRect.width / 2;
    final halfHeight = screenRect.height / 2;

    // Check corners (in local space)
    if ((Offset(localX, localY) - Offset(-halfWidth, -halfHeight)).distance <
        handleSize) {
      return DragMode.resizeTopLeft;
    }
    if ((Offset(localX, localY) - Offset(halfWidth, -halfHeight)).distance <
        handleSize) {
      return DragMode.resizeTopRight;
    }
    if ((Offset(localX, localY) - Offset(-halfWidth, halfHeight)).distance <
        handleSize) {
      return DragMode.resizeBottomLeft;
    }
    if ((Offset(localX, localY) - Offset(halfWidth, halfHeight)).distance <
        handleSize) {
      return DragMode.resizeBottomRight;
    }

    // Check if inside box (in local coordinates)
    if (localX.abs() < halfWidth && localY.abs() < halfHeight) {
      return DragMode.move;
    }

    return DragMode.none;
  }

  void _panStart(DragStartDetails d) {
    for (int i = boxes.length - 1; i >= 0; i--) {
      final screenRect = _normalizedToScreen(boxes[i].rect);
      final mode = _getDragMode(screenRect, d.localPosition, boxes[i].rotation);

      if (mode != DragMode.none) {
        setState(() {
          activeBox = i;
          dragMode = mode;
          lastPos = d.localPosition;
        });
        break;
      }
    }
  }

  void _panUpdate(DragUpdateDetails d) {
    // FIXED: Added curly braces
    if (activeBox == -1 || _renderedImageSize == null || lastPos == null) {
      return;
    }

    final delta = d.localPosition - lastPos!;
    final normalizedDelta = Offset(
      delta.dx / _renderedImageSize!.width,
      delta.dy / _renderedImageSize!.height,
    );

    setState(() {
      final box = boxes[activeBox];

      if (dragMode == DragMode.rotate) {
        // Calculate rotation
        final screenRect = _normalizedToScreen(box.rect);
        final center = _getBoxCenter(screenRect);

        final angle1 = math.atan2(
          lastPos!.dy - center.dy,
          lastPos!.dx - center.dx,
        );
        final angle2 = math.atan2(
          d.localPosition.dy - center.dy,
          d.localPosition.dx - center.dx,
        );

        box.rotation += angle2 - angle1;
      } else {
        Rect newRect = box.rect;

        switch (dragMode) {
          case DragMode.move:
            newRect = newRect.shift(normalizedDelta);
            break;

          case DragMode.resizeTopLeft:
            newRect = Rect.fromLTRB(
              newRect.left + normalizedDelta.dx,
              newRect.top + normalizedDelta.dy,
              newRect.right,
              newRect.bottom,
            );
            break;

          case DragMode.resizeTopRight:
            newRect = Rect.fromLTRB(
              newRect.left,
              newRect.top + normalizedDelta.dy,
              newRect.right + normalizedDelta.dx,
              newRect.bottom,
            );
            break;

          case DragMode.resizeBottomLeft:
            newRect = Rect.fromLTRB(
              newRect.left + normalizedDelta.dx,
              newRect.top,
              newRect.right,
              newRect.bottom + normalizedDelta.dy,
            );
            break;

          case DragMode.resizeBottomRight:
            newRect = Rect.fromLTRB(
              newRect.left,
              newRect.top,
              newRect.right + normalizedDelta.dx,
              newRect.bottom + normalizedDelta.dy,
            );
            break;

          case DragMode.none:
          case DragMode.rotate:
            break;
        }

        // Ensure minimum size (5% of image)
        const minSize = 0.05;
        if (newRect.width < minSize) {
          if (dragMode == DragMode.resizeTopLeft ||
              dragMode == DragMode.resizeBottomLeft) {
            newRect = Rect.fromLTRB(
              newRect.right - minSize,
              newRect.top,
              newRect.right,
              newRect.bottom,
            );
          } else {
            newRect = Rect.fromLTRB(
              newRect.left,
              newRect.top,
              newRect.left + minSize,
              newRect.bottom,
            );
          }
        }
        if (newRect.height < minSize) {
          if (dragMode == DragMode.resizeTopLeft ||
              dragMode == DragMode.resizeTopRight) {
            newRect = Rect.fromLTRB(
              newRect.left,
              newRect.bottom - minSize,
              newRect.right,
              newRect.bottom,
            );
          } else {
            newRect = Rect.fromLTRB(
              newRect.left,
              newRect.top,
              newRect.right,
              newRect.top + minSize,
            );
          }
        }

        // Clamp to image bounds
        newRect = Rect.fromLTRB(
          newRect.left.clamp(0.0, 1.0),
          newRect.top.clamp(0.0, 1.0),
          newRect.right.clamp(0.0, 1.0),
          newRect.bottom.clamp(0.0, 1.0),
        );

        // Ensure rect stays within bounds
        if (newRect.right > 1.0) {
          newRect = newRect.shift(Offset(1.0 - newRect.right, 0));
        }
        if (newRect.bottom > 1.0) {
          newRect = newRect.shift(Offset(0, 1.0 - newRect.bottom));
        }
        if (newRect.left < 0.0) {
          newRect = newRect.shift(Offset(-newRect.left, 0));
        }
        if (newRect.top < 0.0) {
          newRect = newRect.shift(Offset(0, -newRect.top));
        }

        box.rect = newRect;
      }

      lastPos = d.localPosition;
    });
  }

  void _panEnd(_) {
    setState(() {
      activeBox = -1;
      dragMode = DragMode.none;
      lastPos = null;
    });
  }

  void _cropAndShowResult() {
    final original = img.decodeImage(widget.imageBytes)!;
    final List<Uint8List> croppedImages = [];

    for (final box in boxes) {
      // Calculate crop region in pixels
      final x = (box.rect.left * original.width).toInt().clamp(
        0,
        original.width - 1,
      );
      final y = (box.rect.top * original.height).toInt().clamp(
        0,
        original.height - 1,
      );
      final width = (box.rect.width * original.width).toInt().clamp(
        1,
        original.width,
      );
      final height = (box.rect.height * original.height).toInt().clamp(
        1,
        original.height,
      );

      // Crop the region
      var cropped = img.copyCrop(
        original,
        x: x,
        y: y,
        width: width,
        height: height,
      );

      // Apply rotation if needed
      if (box.rotation.abs() > 0.01) {
        final angleDegrees = box.rotation * 180 / math.pi;
        cropped = img.copyRotate(cropped, angle: angleDegrees);
      }

      // FIXED: Use PNG for lossless compression instead of JPEG
      // PNG preserves all image data without quality loss
      croppedImages.add(Uint8List.fromList(img.encodePng(cropped, level: 6)));
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ResultScreen(
          croppedImages: croppedImages,
          examSession: widget.examSession,
        ),
      ),
    );
  }

  Size _applyBoxFit(BoxFit fit, Size input, Size output) {
    final inputAspect = input.width / input.height;
    final outputAspect = output.width / output.height;

    if (fit == BoxFit.contain) {
      if (inputAspect > outputAspect) {
        return Size(output.width, output.width / inputAspect);
      } else {
        return Size(output.height * inputAspect, output.height);
      }
    }
    return input;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Dual Crop - 5 Boxes'), elevation: 2),
      body: LayoutBuilder(
        builder: (context, constraints) {
          _calculateImageBounds(constraints.biggest);

          return GestureDetector(
            onPanStart: _panStart,
            onPanUpdate: _panUpdate,
            onPanEnd: _panEnd,
            child: Stack(
              children: [
                Center(
                  child: FittedBox(
                    child: SizedBox(
                      width: _uiImage!.width.toDouble(),
                      height: _uiImage!.height.toDouble(),
                      child: RawImage(image: _uiImage),
                    ),
                  ),
                ),
                // Draw boxes using CustomPaint
                CustomPaint(
                  size: Size.infinite,
                  painter: CropBoxPainter(
                    boxes: boxes,
                    activeBox: activeBox,
                    imageWidth: _uiImage!.width,
                    imageHeight: _uiImage!.height,
                    normalizedToScreen: _normalizedToScreen,
                    getBoxCenter: _getBoxCenter,
                  ),
                ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _cropAndShowResult,
        icon: const Icon(Icons.crop),
        label: const Text('Crop All (5)'),
      ),
    );
  }
}

// Custom painter for drawing rotated crop boxes
class CropBoxPainter extends CustomPainter {
  final List<CropBox> boxes;
  final int activeBox;
  final int imageWidth;
  final int imageHeight;
  final Rect Function(Rect) normalizedToScreen;
  final Offset Function(Rect) getBoxCenter;

  CropBoxPainter({
    required this.boxes,
    required this.activeBox,
    required this.imageWidth,
    required this.imageHeight,
    required this.normalizedToScreen,
    required this.getBoxCenter,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < boxes.length; i++) {
      final box = boxes[i];
      final isActive = i == activeBox;
      final screenRect = normalizedToScreen(box.rect);
      final center = getBoxCenter(screenRect);

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(box.rotation);
      canvas.translate(-center.dx, -center.dy);

      // Draw border
      final borderPaint = Paint()
        ..color = isActive ? Colors.blue : Colors.greenAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = isActive ? 3 : 2;

      canvas.drawRect(screenRect, borderPaint);

      // Draw fill for active box
      if (isActive) {
        // FIXED: Use withValues() instead of deprecated withOpacity()
        final fillPaint = Paint()
          ..color = Colors.blue.withValues(alpha: 0.1)
          ..style = PaintingStyle.fill;
        canvas.drawRect(screenRect, fillPaint);
      }

      // Draw corner handles
      if (isActive) {
        _drawHandle(canvas, screenRect.topLeft, Colors.blue);
        _drawHandle(canvas, screenRect.topRight, Colors.blue);
        _drawHandle(canvas, screenRect.bottomLeft, Colors.blue);
        _drawHandle(canvas, screenRect.bottomRight, Colors.blue);

        // Draw rotation handle
        const rotateDistance = 70.0;
        final rotatePos = Offset(center.dx, screenRect.top - rotateDistance);
        _drawRotationHandle(canvas, rotatePos, center);
      }

      canvas.restore();

      // Draw labels (unrotated)
      _drawLabel(canvas, screenRect, center, box, isActive);
    }
  }

  void _drawHandle(Canvas canvas, Offset position, Color color) {
    final handlePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.drawCircle(position, 8, handlePaint);
    canvas.drawCircle(position, 8, borderPaint);
  }

  void _drawRotationHandle(Canvas canvas, Offset position, Offset center) {
    // Draw line to center
    // FIXED: Use withValues() instead of deprecated withOpacity()
    final linePaint = Paint()
      ..color = Colors.purple.withValues(alpha: 0.5)
      ..strokeWidth = 2;
    canvas.drawLine(position, Offset(center.dx, position.dy + 20), linePaint);

    // Draw rotation handle
    final handlePaint = Paint()
      ..color = Colors.purple
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.drawCircle(position, 10, handlePaint);
    canvas.drawCircle(position, 10, borderPaint);

    // Draw rotation icon (simple arrow)
    final iconPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: position, radius: 5),
      -math.pi / 2,
      math.pi * 1.5,
      false,
      iconPaint,
    );
  }

  void _drawLabel(
    Canvas canvas,
    Rect screenRect,
    Offset center,
    CropBox box,
    bool isActive,
  ) {
    // Draw ID label
    final idTextPainter = TextPainter(
      text: TextSpan(
        text: '#${box.id}',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    idTextPainter.layout();

    final idBgRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        screenRect.left + 4,
        screenRect.top + 4,
        idTextPainter.width + 16,
        idTextPainter.height + 8,
      ),
      const Radius.circular(12),
    );

    final idBgPaint = Paint()
      ..color = isActive ? Colors.blue : Colors.greenAccent;

    canvas.drawRRect(idBgRect, idBgPaint);
    idTextPainter.paint(
      canvas,
      Offset(screenRect.left + 12, screenRect.top + 8),
    );

    // Draw size label
    final width = (box.rect.width * imageWidth).toInt();
    final height = (box.rect.height * imageHeight).toInt();
    final sizeTextPainter = TextPainter(
      text: TextSpan(
        text: '$width×$height',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    sizeTextPainter.layout();

    final sizeBgRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        screenRect.right - sizeTextPainter.width - 12,
        screenRect.bottom - sizeTextPainter.height - 10,
        sizeTextPainter.width + 12,
        sizeTextPainter.height + 6,
      ),
      const Radius.circular(8),
    );

    // FIXED: Use withValues() instead of deprecated withOpacity()
    final sizeBgPaint = Paint()..color = Colors.black.withValues(alpha: 0.6);

    canvas.drawRRect(sizeBgRect, sizeBgPaint);
    sizeTextPainter.paint(
      canvas,
      Offset(
        screenRect.right - sizeTextPainter.width - 6,
        screenRect.bottom - sizeTextPainter.height - 7,
      ),
    );

    // Draw rotation angle if rotated
    if (box.rotation.abs() > 0.01) {
      final angle = (box.rotation * 180 / math.pi).toStringAsFixed(0);
      final angleTextPainter = TextPainter(
        text: TextSpan(
          text: '$angle°',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      angleTextPainter.layout();

      final angleBgRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          screenRect.right - angleTextPainter.width - 12,
          screenRect.top + 4,
          angleTextPainter.width + 12,
          angleTextPainter.height + 6,
        ),
        const Radius.circular(8),
      );

      // FIXED: Use withValues() instead of deprecated withOpacity()
      final angleBgPaint = Paint()..color = Colors.purple.withValues(alpha: 0.8);

      canvas.drawRRect(angleBgRect, angleBgPaint);
      angleTextPainter.paint(
        canvas,
        Offset(
          screenRect.right - angleTextPainter.width - 6,
          screenRect.top + 7,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(CropBoxPainter oldDelegate) => true;
}