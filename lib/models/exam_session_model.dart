import '../../models/pre_board_model.dart';

class ExamSession {
  final List<PreBoardExamQuestion> questions;
  final int durationSeconds;
  final DateTime examStartTime;
  final String csvPath;

  ExamSession({
    required this.questions,
    required this.durationSeconds,
    required this.examStartTime,
    required this.csvPath,
  });
}