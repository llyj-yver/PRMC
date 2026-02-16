import 'dart:async';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../../models/pre_board_model.dart';
import '../../services/pre_board_csvparser.dart';
import '../camera/camera_screen.dart';
import '../models/exam_session_model.dart';

class ExamScreenScantron extends StatefulWidget {
  final String csvPath;
  final int examDurationSeconds;
  const ExamScreenScantron({super.key, required this.csvPath, required this.examDurationSeconds});

  @override
  State<ExamScreenScantron> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreenScantron> {
  List<PreBoardExamQuestion> questions = [];
  bool isLoading = true;
  late Timer timer;
  int remainingSeconds = 0;
  late DateTime examStartTime;

  // Modern blue theme colors
  final Color primaryBlue = const Color(0xFF2196F3);
  final Color darkBlue = const Color(0xFF1976D2);
  final Color lightBlue = const Color(0xFFE3F2FD);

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
        goToCamera();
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

  Future<void> goToCamera() async {
    timer.cancel();

    // Calculate duration
    final durationSeconds = DateTime.now().difference(examStartTime).inSeconds;

    // Create exam session
    final examSession = ExamSession(
      questions: questions,
      durationSeconds: durationSeconds,
      examStartTime: examStartTime,
      csvPath: widget.csvPath,
    );

    // Get available cameras
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No camera available')),
      );
      return;
    }

    if (!mounted) return;

    // Navigate to camera with exam session
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => CameraScreen(
          camera: cameras.first,
          examSession: examSession,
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
        itemCount: questions.length + 1, // +1 for finish button
        itemBuilder: (context, index) {
          // Finish button
          if (index == questions.length) {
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
                  onPressed: goToCamera,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    minimumSize: Size(double.infinity, isTablet ? 64 : 56),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    "Scan your answer sheet",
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
          
          // Question card (read-only)
          final q = questions[index];

          return _QuestionCard(
            questionIndex: index,
            question: q,
            primaryBlue: primaryBlue,
            darkBlue: darkBlue,
            lightBlue: lightBlue,
            isTablet: isTablet,
          );
        },
      ),
    );
  }

  String formatTime(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return "${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}";
  }
}

// Read-only Question Card Widget
class _QuestionCard extends StatelessWidget {
  final int questionIndex;
  final PreBoardExamQuestion question;
  final Color primaryBlue;
  final Color darkBlue;
  final Color lightBlue;
  final bool isTablet;

  const _QuestionCard({
    required this.questionIndex,
    required this.question,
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
          color: Colors.grey.withValues(alpha:0.2),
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
              isTablet: isTablet,
            ),
            _OptionTile(
              letter: 'B',
              text: question.b,
              isTablet: isTablet,
            ),
            _OptionTile(
              letter: 'C',
              text: question.c,
              isTablet: isTablet,
            ),
            _OptionTile(
              letter: 'D',
              text: question.d,
              isTablet: isTablet,
            ),
          ],
        ),
      ),
    );
  }
}

// Read-only Option Tile Widget
class _OptionTile extends StatelessWidget {
  final String letter;
  final String text;
  final bool isTablet;

  const _OptionTile({
    required this.letter,
    required this.text,
    required this.isTablet,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.all(isTablet ? 14 : 12),
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha:0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.grey.withValues(alpha:0.2),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: isTablet ? 36 : 32,
            height: isTablet ? 36 : 32,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.grey.withValues(alpha:0.3),
                width: 2,
              ),
            ),
            child: Center(
              child: Text(
                letter,
                style: TextStyle(
                  color: Colors.grey.shade700,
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
                color: Colors.grey.shade800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}