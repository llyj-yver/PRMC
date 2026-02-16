import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../database/pre_board_db.dart';

class CourseAverageSpiderChart extends StatefulWidget {
  const CourseAverageSpiderChart({super.key});

  @override
  State<CourseAverageSpiderChart> createState() => _CourseAverageSpiderChartState();
}

class _CourseAverageSpiderChartState extends State<CourseAverageSpiderChart> {
  List<Map<String, dynamic>> averages = [];
  bool isLoading = true;
  bool isBreakdownExpanded = false;

  // ==================== BLUE & WHITE COLORS ====================
  final Color primaryBlue = const Color(0xFF2196F3);
  final Color darkBlue = const Color(0xFF1976D2);
  final Color lightBlue = const Color(0xFF64B5F6);
  final Color bgWhite = Colors.white;
  final Color cardWhite = const Color(0xFFFAFAFA);
  final Color textDark = const Color(0xFF212121);
  final Color textGray = const Color(0xFF757575);
  final Color borderGray = const Color(0xFFE0E0E0);
  final Color accentBlue = const Color(0xFFE3F2FD);

  @override
  void initState() {
    super.initState();
    loadAverages();
  }

  Future<void> loadAverages() async {
    final data = await ExamDatabase.getCourseAverages();
    setState(() {
      averages = data;
      isLoading = false;
    });
  }

  Color _getScoreColor(double percentage) {
    if (percentage >= 85) return const Color(0xFF4CAF50); // Green
    if (percentage >= 70) return primaryBlue; // Blue
    if (percentage >= 50) return const Color(0xFFFF9800); // Orange
    return const Color(0xFFF44336); // Red
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Center(
        child: CircularProgressIndicator(color: primaryBlue),
      );
    }

    if (averages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.bar_chart, size: 64, color: textGray.withValues(alpha: 0.5)),
            const SizedBox(height: 16),
            Text(
              'No data available',
              style: TextStyle(color: textGray, fontSize: 16),
            ),
          ],
        ),
      );
    }

    // Prepare data for radar chart
    final List<double> dataValues = averages
        .map((course) => (course['average'] as double))
        .toList();

    // Use course codes (Course 1, Course 2, etc.) for the spider chart
    final List<String> courseLabels = List.generate(
      averages.length,
      (index) => 'C${index + 1}',
    );

    // Full course names for the breakdown
    final List<String> fullLabels = averages
        .map((course) => course['course_code'] as String)
        .toList();

    // Calculate overall average
    final overallAverage = dataValues.reduce((a, b) => a + b) / dataValues.length;

    return SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderGray.withValues(alpha: 0.3), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 20,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with overall stats
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Performance Overview',
                  style: TextStyle(
                    color: textDark,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${averages.length} courses tracked',
                  style: TextStyle(
                    color: textGray,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primaryBlue, lightBlue],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: primaryBlue.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Overall Average: ',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '${overallAverage.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Spider/Radar Chart with course codes
            SizedBox(
              height: 280,
              child: RadarChart(
                RadarChartData(
                  radarShape: RadarShape.polygon,
                  tickCount: 5,
                  ticksTextStyle: TextStyle(
                    color: textGray.withValues(alpha: 0.6),
                    fontSize: 9,
                    fontWeight: FontWeight.w500,
                  ),
                  radarBorderData: BorderSide(
                    color: primaryBlue.withValues(alpha: 0.3),
                    width: 2,
                  ),
                  gridBorderData: BorderSide(
                    color: borderGray.withValues(alpha: 0.3),
                    width: 1,
                  ),
                  tickBorderData: const BorderSide(
                    color: Colors.transparent,
                    width: 0,
                  ),
                  getTitle: (index, angle) {
                    if (index >= courseLabels.length) return const RadarChartTitle(text: '');

                    return RadarChartTitle(
                      text: courseLabels[index],
                      angle: 0,
                      positionPercentageOffset: 0.15,
                    );
                  },
                  dataSets: [
                    RadarDataSet(
                      fillColor: primaryBlue.withValues(alpha: 0.15),
                      borderColor: primaryBlue,
                      borderWidth: 2.5,
                      entryRadius: 3,
                      dataEntries: dataValues
                          .map((value) => RadarEntry(value: value))
                          .toList(),
                    ),
                  ],
                  titleTextStyle: TextStyle(
                    color: textDark,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                  titlePositionPercentageOffset: 0.15,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Course code legend - Cleaner grid layout
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: accentBlue.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: primaryBlue.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline, size: 16, color: primaryBlue),
                      const SizedBox(width: 6),
                      Text(
                        'Course Codes',
                        style: TextStyle(
                          color: darkBlue,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 3.5,
                    ),
                    itemCount: averages.length,
                    itemBuilder: (context, index) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: primaryBlue.withValues(alpha: 0.2)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: primaryBlue,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                courseLabels[index],
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                fullLabels[index],
                                style: TextStyle(
                                  color: textDark,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Collapsible Course Breakdown
            Container(
              decoration: BoxDecoration(
                color: bgWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderGray.withValues(alpha: 0.3)),
              ),
              child: Column(
                children: [
                  // Dropdown Header
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          isBreakdownExpanded = !isBreakdownExpanded;
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 4,
                              height: 18,
                              decoration: BoxDecoration(
                                color: primaryBlue,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Course Breakdown',
                                style: TextStyle(
                                  color: textDark,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Icon(
                              isBreakdownExpanded
                                  ? Icons.keyboard_arrow_up
                                  : Icons.keyboard_arrow_down,
                              color: primaryBlue,
                              size: 24,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Expandable Content
                  if (isBreakdownExpanded) ...[
                    Divider(
                      color: borderGray.withValues(alpha: 0.5),
                      height: 1,
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: averages.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final course = averages[index];
                          final average = course['average'] as double;
                          final scoreColor = _getScoreColor(average);

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: cardWhite,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: scoreColor.withValues(alpha: 0.2),
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                // Course code badge
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: primaryBlue,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    courseLabels[index],
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                // Score only (no course name)
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: scoreColor.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${average.toStringAsFixed(1)}%',
                                      style: TextStyle(
                                        color: scoreColor,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}