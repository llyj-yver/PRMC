import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../database/pre_board_db.dart';
import '../../models/pre_board_model.dart';
import '../../screens/assessment_screen.dart';

class ExamGradingService {
  // Modern blue theme colors
  static const Color primaryBlue = Color(0xFF2196F3);
  static const Color darkBlue = Color(0xFF1976D2);
  static const Color lightBlue = Color(0xFFE3F2FD);

  /// Grade the exam by comparing detected answers with correct answers
  static Map<String, dynamic> gradeExam(
    List<PreBoardExamQuestion> questions,
    List<String> detectedAnswers,
  ) {
    int totalCorrect = 0;
    Map<String, int> correctPerCourse = {};
    Map<String, int> totalPerCourse = {};

    // Ensure we don't go beyond the number of questions
    final answersToCheck = math.min(detectedAnswers.length, questions.length);

    for (int i = 0; i < answersToCheck; i++) {
      final q = questions[i];
      totalPerCourse[q.courseCode] = (totalPerCourse[q.courseCode] ?? 0) + 1;

      if (detectedAnswers[i] == q.answer) {
        totalCorrect++;
        correctPerCourse[q.courseCode] = (correctPerCourse[q.courseCode] ?? 0) + 1;
      }
    }

    return {
      'totalCorrect': totalCorrect,
      'totalQuestions': questions.length,
      'correctPerCourse': correctPerCourse,
      'totalPerCourse': totalPerCourse,
    };
  }

  /// Save exam results to database
  static Future<int> saveToDatabase(
    int totalCorrect,
    int totalQuestions,
    int durationSeconds,
    Map<String, int> correctPerCourse,
    Map<String, int> totalPerCourse,
  ) async {
    final examId = await ExamDatabase.insertExamSession(
      totalCorrect,
      totalQuestions,
      durationSeconds,
    );

    for (final course in totalPerCourse.keys) {
      await ExamDatabase.insertCourseScore(
        examId,
        course,
        correctPerCourse[course] ?? 0,
        totalPerCourse[course]!,
      );
    }

    return examId;
  }

  /// Show spider chart dialog with results
  static void showResultDialog(
    BuildContext context,
    int totalCorrect,
    int totalQuestions,
    Map<String, int> correctPerCourse,
    Map<String, int> totalPerCourse,
  ) {
    // Calculate ranking
    List<MapEntry<String, double>> ranking = [];
    totalPerCourse.forEach((course, total) {
      final correct = correctPerCourse[course] ?? 0;
      final percent = (correct / total) * 100;
      ranking.add(MapEntry(course, percent));
    });

    ranking.sort((a, b) => b.value.compareTo(a.value));

    // Find lowest scoring course
    final lowestCourse = ranking.isEmpty ? null : ranking.last;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500, maxHeight: 700),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primaryBlue, darkBlue],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.emoji_events, color: Colors.white, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      "Exam Completed!",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Score: $totalCorrect/$totalQuestions",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
              ),

              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      // Spider Chart
                      if (ranking.isNotEmpty) ...[
                        const Text(
                          "Course Performance",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1976D2),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 250,
                          child: SpiderChart(ranking: ranking, primaryBlue: primaryBlue),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // Focus message
                      if (lowestCourse != null) ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3E0),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFFFB74D)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.lightbulb_outline, color: Color(0xFFFF9800)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  "Focus on ${lowestCourse.key} - it needs more attention!",
                                  style: const TextStyle(
                                    color: Color(0xFFE65100),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],

                      // Action Buttons
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const TestSelectionScreen(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.menu_book),
                        label: const Text("Assessment Materials"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          minimumSize: const Size(double.infinity, 50),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () {
                          Navigator.pop(context); // Close dialog
                          Navigator.pop(context); // Go back
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryBlue,
                          side: BorderSide(color: primaryBlue),
                          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          minimumSize: const Size(double.infinity, 50),
                        ),
                        child: const Text("Close"),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Spider Chart Widget
class SpiderChart extends StatelessWidget {
  final List<MapEntry<String, double>> ranking;
  final Color primaryBlue;

  const SpiderChart({
    super.key,
    required this.ranking,
    required this.primaryBlue,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: SpiderChartPainter(ranking: ranking, primaryBlue: primaryBlue),
      child: Container(),
    );
  }
}

class SpiderChartPainter extends CustomPainter {
  final List<MapEntry<String, double>> ranking;
  final Color primaryBlue;

  SpiderChartPainter({required this.ranking, required this.primaryBlue});

  @override
  void paint(Canvas canvas, Size size) {
    if (ranking.isEmpty) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2.5;
    final angleStep = (2 * math.pi) / ranking.length;

    // Draw grid circles
    final gridPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (int i = 1; i <= 5; i++) {
      canvas.drawCircle(center, radius * i / 5, gridPaint);
    }

    // Draw axis lines and labels
    final axisPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.3)
      ..strokeWidth = 1;

    for (int i = 0; i < ranking.length; i++) {
      final angle = -math.pi / 2 + i * angleStep;
      final endPoint = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      canvas.drawLine(center, endPoint, axisPaint);

      // Draw labels
      final labelPoint = Offset(
        center.dx + (radius + 30) * math.cos(angle),
        center.dy + (radius + 30) * math.sin(angle),
      );

      final textPainter = TextPainter(
        text: TextSpan(
          text: ranking[i].key,
          style: const TextStyle(
            color: Color(0xFF1976D2),
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(
          labelPoint.dx - textPainter.width / 2,
          labelPoint.dy - textPainter.height / 2,
        ),
      );
    }

    // Draw data polygon
    final dataPaint = Paint()
      ..color = primaryBlue.withValues(alpha: 0.3)
      ..style = PaintingStyle.fill;

    final dataPath = Path();
    for (int i = 0; i < ranking.length; i++) {
      final angle = -math.pi / 2 + i * angleStep;
      final value = ranking[i].value / 100; // normalize to 0-1
      final point = Offset(
        center.dx + radius * value * math.cos(angle),
        center.dy + radius * value * math.sin(angle),
      );
      if (i == 0) {
        dataPath.moveTo(point.dx, point.dy);
      } else {
        dataPath.lineTo(point.dx, point.dy);
      }
    }
    dataPath.close();
    canvas.drawPath(dataPath, dataPaint);

    // Draw data border
    final borderPaint = Paint()
      ..color = primaryBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawPath(dataPath, borderPaint);

    // Draw data points
    final pointPaint = Paint()
      ..color = primaryBlue
      ..style = PaintingStyle.fill;

    for (int i = 0; i < ranking.length; i++) {
      final angle = -math.pi / 2 + i * angleStep;
      final value = ranking[i].value / 100;
      final point = Offset(
        center.dx + radius * value * math.cos(angle),
        center.dy + radius * value * math.sin(angle),
      );
      canvas.drawCircle(point, 4, pointPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}