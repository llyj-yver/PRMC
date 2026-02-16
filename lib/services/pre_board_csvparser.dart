import 'package:flutter/services.dart';
import '../models/pre_board_model.dart';
import 'package:csv/csv.dart';

class CsvExamParser {
  static Future<List<PreBoardExamQuestion>> load(String path) async {
    final csvString = await rootBundle.loadString(path);
    final rows = const CsvToListConverter().convert(csvString);

    final questions = <PreBoardExamQuestion>[];

    for (var row in rows) {
      // Skip rows that don't have enough columns
      if (row.length < 7) continue;

      // Skip empty rows
      if (row.every((cell) => cell.toString().trim().isEmpty)) continue;

      questions.add(PreBoardExamQuestion(
        question: row[0].toString(),
        a: row[1].toString(),
        b: row[2].toString(),
        c: row[3].toString(),
        d: row[4].toString(),
        answer: row[5].toString(),
        courseCode: row[6].toString(),
      ));
    }

    return questions;
  }
}
