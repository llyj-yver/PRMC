import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:prmc/screens/assessment_screen.dart';
import '../../database/pre_board_db.dart';
import '../../models/pre_board_model.dart';
import '../../services/pre_board_csvparser.dart';

class ExamScreen extends StatefulWidget {
  final String csvPath;
  final int examDurationSeconds;
  const ExamScreen({super.key, required this.csvPath, required this.examDurationSeconds});

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  List<PreBoardExamQuestion> questions = [];
  bool isLoading = true;
  Map<int, String> selectedAnswers = {};
  late Timer timer;
  int remainingSeconds = 0;
  late DateTime examStartTime;

  // Modern blue theme colors
  final Color primaryBlue = const Color(0xFF2196F3);
  final Color darkBlue = const Color(0xFF1976D2);
  final Color lightBlue = const Color(0xFFE3F2FD);
  final Color accentBlue = const Color(0xFF64B5F6);

  @override
  void initState() {
    super.initState();
    remainingSeconds = widget.examDurationSeconds;
    examStartTime = DateTime.now();
    startTimer();
    loadQuestions();
  }

  void startTimer() {
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (mounted) {
        setState(() {
          remainingSeconds--;
        });
      }
      if (remainingSeconds <= 0) {
        timer.cancel();
        finishExam();
      }
    });
  }

  Future<void> loadQuestions() async {
    try {
      final allQuestions = await CsvExamParser.load(widget.csvPath);
      if (allQuestions.isNotEmpty) {
        questions = allQuestions.sublist(1);
      }
    } catch (e) {
      questions = [];
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> finishExam() async {
    timer.cancel();

    int totalCorrect = 0;
    Map<String, int> correctPerCourse = {};
    Map<String, int> totalPerCourse = {};

    for (int i = 0; i < questions.length; i++) {
      final q = questions[i];
      totalPerCourse[q.courseCode] = (totalPerCourse[q.courseCode] ?? 0) + 1;
      if (selectedAnswers[i] == q.answer) {
        totalCorrect++;
        correctPerCourse[q.courseCode] = (correctPerCourse[q.courseCode] ?? 0) + 1;
      }
    }

    final durationSeconds = DateTime.now().difference(examStartTime).inSeconds;

    final examId = await ExamDatabase.insertExamSession(
      totalCorrect,
      questions.length,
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

    if (!mounted) return;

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
                      "Score: $totalCorrect/${questions.length}",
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
                          Navigator.pop(context); // Go back to home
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

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;
    final horizontalPadding = isTablet ? 24.0 : 16.0;
    
    if (isLoading) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: primaryBlue),
              const SizedBox(height: 16),
              Text(
                "Loading questions...",
                style: TextStyle(color: darkBlue, fontSize: 16),
              ),
            ],
          ),
        ),
      );
    }

    if (questions.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Text(
            'No questions found',
            style: TextStyle(color: darkBlue, fontSize: 18),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FF),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        title: Text(
          "Pre-Board Exam",
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: isTablet ? 22 : 18,
          ),
        ),
        actions: [
          Container(
            margin: EdgeInsets.symmetric(
              vertical: 8,
              horizontal: isTablet ? 24 : 16,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: isTablet ? 20 : 16,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha:0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(Icons.timer, size: isTablet ? 22 : 20),
                const SizedBox(width: 8),
                Text(
                  formatTime(remainingSeconds),
                  style: TextStyle(
                    fontSize: isTablet ? 18 : 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: ListView.builder(
        padding: EdgeInsets.all(horizontalPadding),
        itemCount: questions.length + 2, // +2 for progress card and submit button
        itemBuilder: (context, index) {
          // Progress card
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Container(
                padding: EdgeInsets.all(isTablet ? 20 : 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: primaryBlue.withValues(alpha:0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Progress",
                          style: TextStyle(
                            color: darkBlue,
                            fontWeight: FontWeight.w600,
                            fontSize: isTablet ? 18 : 16,
                          ),
                        ),
                        Text(
                          "${selectedAnswers.length}/${questions.length}",
                          style: TextStyle(
                            color: primaryBlue,
                            fontWeight: FontWeight.bold,
                            fontSize: isTablet ? 18 : 16,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: selectedAnswers.length / questions.length,
                        backgroundColor: lightBlue,
                        valueColor: AlwaysStoppedAnimation<Color>(primaryBlue),
                        minHeight: isTablet ? 10 : 8,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          
          // Submit button
          if (index == questions.length + 1) {
            return Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 32),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primaryBlue, darkBlue],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: primaryBlue.withValues(alpha:0.4),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: finishExam,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    minimumSize: Size(double.infinity, isTablet ? 64 : 56),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    "Submit Exam",
                    style: TextStyle(
                      fontSize: isTablet ? 20 : 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            );
          }
          
          // Question card
          final i = index - 1;
          final q = questions[i];
          final isAnswered = selectedAnswers.containsKey(i);

          return _QuestionCard(
            questionIndex: i,
            question: q,
            isAnswered: isAnswered,
            selectedAnswer: selectedAnswers[i],
            onAnswerSelected: (answer) {
              setState(() => selectedAnswers[i] = answer);
            },
            primaryBlue: primaryBlue,
            darkBlue: darkBlue,
            lightBlue: lightBlue,
            isTablet: isTablet,
          );
        },
      ),
    );
  }

  Widget _buildOption(String letter, String text, int questionIndex) {
    final isSelected = selectedAnswers[questionIndex] == letter;
    
    return GestureDetector(
      onTap: () => setState(() => selectedAnswers[questionIndex] = letter),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? lightBlue : Colors.grey.withValues(alpha:0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? primaryBlue : Colors.grey.withValues(alpha:0.2),
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: isSelected ? primaryBlue : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? primaryBlue : Colors.grey.withValues(alpha:0.3),
                  width: 2,
                ),
              ),
              child: Center(
                child: Text(
                  letter,
                  style: TextStyle(
                    color: isSelected ? Colors.white : darkBlue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 15,
                  color: darkBlue,
                  fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String formatTime(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return "${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}";
  }
}

// Optimized Question Card Widget
class _QuestionCard extends StatelessWidget {
  final int questionIndex;
  final PreBoardExamQuestion question;
  final bool isAnswered;
  final String? selectedAnswer;
  final Function(String) onAnswerSelected;
  final Color primaryBlue;
  final Color darkBlue;
  final Color lightBlue;
  final bool isTablet;

  const _QuestionCard({
    required this.questionIndex,
    required this.question,
    required this.isAnswered,
    required this.selectedAnswer,
    required this.onAnswerSelected,
    required this.primaryBlue,
    required this.darkBlue,
    required this.lightBlue,
    required this.isTablet,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAnswered ? primaryBlue.withValues(alpha:0.3) : Colors.grey.withValues(alpha:0.2),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: primaryBlue.withValues(alpha:0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(isTablet ? 20 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isTablet ? 14 : 12,
                    vertical: isTablet ? 8 : 6,
                  ),
                  decoration: BoxDecoration(
                    color: lightBlue,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    "Q${questionIndex + 1}",
                    style: TextStyle(
                      color: darkBlue,
                      fontWeight: FontWeight.bold,
                      fontSize: isTablet ? 16 : 14,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    question.question,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: isTablet ? 18 : 16,
                      color: darkBlue,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _OptionTile(
              letter: 'A',
              text: question.a,
              isSelected: selectedAnswer == 'A',
              onTap: () => onAnswerSelected('A'),
              primaryBlue: primaryBlue,
              darkBlue: darkBlue,
              lightBlue: lightBlue,
              isTablet: isTablet,
            ),
            _OptionTile(
              letter: 'B',
              text: question.b,
              isSelected: selectedAnswer == 'B',
              onTap: () => onAnswerSelected('B'),
              primaryBlue: primaryBlue,
              darkBlue: darkBlue,
              lightBlue: lightBlue,
              isTablet: isTablet,
            ),
            _OptionTile(
              letter: 'C',
              text: question.c,
              isSelected: selectedAnswer == 'C',
              onTap: () => onAnswerSelected('C'),
              primaryBlue: primaryBlue,
              darkBlue: darkBlue,
              lightBlue: lightBlue,
              isTablet: isTablet,
            ),
            _OptionTile(
              letter: 'D',
              text: question.d,
              isSelected: selectedAnswer == 'D',
              onTap: () => onAnswerSelected('D'),
              primaryBlue: primaryBlue,
              darkBlue: darkBlue,
              lightBlue: lightBlue,
              isTablet: isTablet,
            ),
          ],
        ),
      ),
    );
  }
}

// Optimized Option Tile Widget
class _OptionTile extends StatelessWidget {
  final String letter;
  final String text;
  final bool isSelected;
  final VoidCallback onTap;
  final Color primaryBlue;
  final Color darkBlue;
  final Color lightBlue;
  final bool isTablet;

  const _OptionTile({
    required this.letter,
    required this.text,
    required this.isSelected,
    required this.onTap,
    required this.primaryBlue,
    required this.darkBlue,
    required this.lightBlue,
    required this.isTablet,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: EdgeInsets.all(isTablet ? 14 : 12),
        decoration: BoxDecoration(
          color: isSelected ? lightBlue : Colors.grey.withValues(alpha:0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? primaryBlue : Colors.grey.withValues(alpha:0.2),
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: isTablet ? 36 : 32,
              height: isTablet ? 36 : 32,
              decoration: BoxDecoration(
                color: isSelected ? primaryBlue : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? primaryBlue : Colors.grey.withValues(alpha:0.3),
                  width: 2,
                ),
              ),
              child: Center(
                child: Text(
                  letter,
                  style: TextStyle(
                    color: isSelected ? Colors.white : darkBlue,
                    fontWeight: FontWeight.bold,
                    fontSize: isTablet ? 16 : 14,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: isTablet ? 17 : 15,
                  color: darkBlue,
                  fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal,
                ),
              ),
            ),
          ],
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
      ..color = Colors.grey.withValues(alpha:0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (int i = 1; i <= 5; i++) {
      canvas.drawCircle(center, radius * i / 5, gridPaint);
    }

    // Draw axis lines and labels
    final axisPaint = Paint()
      ..color = Colors.grey.withValues(alpha:0.3)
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
          style: TextStyle(
            color: const Color(0xFF1976D2),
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
      ..color = primaryBlue.withValues(alpha:0.3)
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