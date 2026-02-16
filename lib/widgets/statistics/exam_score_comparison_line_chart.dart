import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../database/exam_db.dart' as exam_db;
import '../../database/pre_board_db.dart' as preboard_db;

class PreTestPreBoardComparisonChart extends StatelessWidget {
  const PreTestPreBoardComparisonChart({super.key});

  Future<Map<String, dynamic>> _loadData() async {
    // Get pre-test results from exam_db
    final preTestResults = await exam_db.ExamDatabase.instance.getResultsByType('pre-test');
    
    // Get pre-board results from pre_board_db
    final preBoardResults = await preboard_db.ExamDatabase.getLastFourExamSessions();

    // Calculate pre-test average
    double preTestAverage = 0;
    if (preTestResults.isNotEmpty) {
      final totalPercentage = preTestResults.map((e) => (e.score / e.totalQuestions) * 100).reduce((a, b) => a + b);
      preTestAverage = totalPercentage / preTestResults.length;
    }

    // Convert pre-board results to percentages
    List<double> preBoardPercentages = preBoardResults.map((e) => (e['percentage'] as num).toDouble()).toList();

    return {
      'preTestAverage': preTestAverage,
      'preBoardResults': preBoardPercentages,
      'preBoardCount': preBoardResults.length,
    };
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _loadData(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(
              color: const Color(0xFF2196F3),
              strokeWidth: 3,
            ),
          );
        }

        if (!snapshot.hasData) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.insert_chart_outlined_rounded,
                  size: 64,
                  color: Colors.grey[300],
                ),
                const SizedBox(height: 16),
                Text(
                  "No data available",
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        }

        final double preTestAverage = snapshot.data!['preTestAverage'];
        final List<double> preBoardPercentages = snapshot.data!['preBoardResults'];
        final int preBoardCount = snapshot.data!['preBoardCount'];

        if (preBoardPercentages.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2196F3).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.analytics_outlined,
                    size: 48,
                    color: Color(0xFF2196F3),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  "Take a pre-board exam",
                  style: TextStyle(
                    color: Colors.grey[700],
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "to see comparison",
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          );
        }

        List<FlSpot> preTestLine = [];
        List<FlSpot> preBoardLine = [];

        for (int i = 0; i < preBoardPercentages.length; i++) {
          preTestLine.add(FlSpot(i.toDouble(), preTestAverage));
          preBoardLine.add(FlSpot(i.toDouble(), preBoardPercentages[i]));
        }

        double maxY = [
          preTestAverage,
          ...preBoardPercentages
        ].reduce((a, b) => a > b ? a : b);
        maxY = (maxY + 5).ceilToDouble();
        if (maxY < 100) maxY = 100;

        // Calculate improvement
        final latestPreBoard = preBoardPercentages.last;
        final improvement = latestPreBoard - preTestAverage;

        return SingleChildScrollView(
          child: Container(
            margin: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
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
                // Header Section
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF2196F3),
                        Color(0xFF1976D2),
                      ],
                    ),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.trending_up_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Performance Analytics",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  "Pre-test vs Pre-board",
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Stats Cards - Stacked vertically for mobile
                      _buildMobileStatCard(
                        icon: Icons.school_outlined,
                        label: "Pre-test Average",
                        value: "${preTestAverage.toStringAsFixed(1)}%",
                        color: const Color(0xFF1976D2),
                      ),
                      const SizedBox(height: 8),
                      _buildMobileStatCard(
                        icon: Icons.stars_rounded,
                        label: "Latest Pre-board",
                        value: "${latestPreBoard.toStringAsFixed(1)}%",
                        color: const Color(0xFF2196F3),
                      ),
                      const SizedBox(height: 8),
                      _buildMobileStatCard(
                        icon: Icons.repeat_rounded,
                        label: "Total Attempts",
                        value: preBoardCount.toString(),
                        color: const Color(0xFF1976D2),
                      ),

                      const SizedBox(height: 20),

                      // Legend
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            _buildCompactLegend("Pre-test Avg", const Color(0xFF1976D2)),
                            const SizedBox(height: 6),
                            _buildCompactLegend("Pre-board", const Color(0xFF2196F3)),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Chart - Made taller for mobile
                      AspectRatio(
                        aspectRatio: 1.1,
                        child: LineChart(
                          LineChartData(
                            minX: 0,
                            maxX: (preBoardPercentages.length - 1).toDouble(),
                            minY: 0,
                            maxY: maxY,
                            lineBarsData: [
                              // Pre-test average line
                              LineChartBarData(
                                spots: preTestLine,
                                isCurved: true,
                                curveSmoothness: 0.35,
                                color: const Color(0xFF1976D2),
                                barWidth: 2.5,
                                dotData: const FlDotData(show: false),
                                dashArray: [6, 4],
                                belowBarData: BarAreaData(
                                  show: true,
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      const Color(0xFF1976D2).withValues(alpha: 0.2),
                                      const Color(0xFF1976D2).withValues(alpha: 0.02),
                                    ],
                                  ),
                                ),
                              ),
                              // Pre-board scores
                              LineChartBarData(
                                spots: preBoardLine,
                                isCurved: true,
                                curveSmoothness: 0.35,
                                color: const Color(0xFF2196F3),
                                barWidth: 3,
                                dotData: FlDotData(
                                  show: true,
                                  getDotPainter: (spot, percent, barData, index) {
                                    return FlDotCirclePainter(
                                      radius: 5,
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                      strokeColor: const Color(0xFF2196F3),
                                    );
                                  },
                                ),
                                belowBarData: BarAreaData(
                                  show: true,
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      const Color(0xFF2196F3).withValues(alpha: 0.25),
                                      const Color(0xFF2196F3).withValues(alpha: 0.02),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            titlesData: FlTitlesData(
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 30,
                                  interval: 1,
                                  getTitlesWidget: (value, meta) {
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        "#${value.toInt() + 1}",
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 38,
                                  interval: 20,
                                  getTitlesWidget: (value, meta) {
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: Text(
                                        "${value.toInt()}%",
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            gridData: FlGridData(
                              show: true,
                              drawVerticalLine: false,
                              horizontalInterval: 20,
                              getDrawingHorizontalLine: (value) {
                                return FlLine(
                                  color: Colors.grey[200],
                                  strokeWidth: 1,
                                );
                              },
                            ),
                            borderData: FlBorderData(
                              show: true,
                              border: Border(
                                bottom: BorderSide(color: Colors.grey[300]!, width: 1.5),
                                left: BorderSide(color: Colors.grey[300]!, width: 1.5),
                              ),
                            ),
                            lineTouchData: LineTouchData(
                              enabled: true,
                              touchTooltipData: LineTouchTooltipData(
                                getTooltipColor: (touchedSpot) => const Color(0xFF2D2F31),
                                tooltipPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                getTooltipItems: (touchedSpots) {
                                  return touchedSpots.map((spot) {
                                    final isPreTest = spot.barIndex == 0;
                                    return LineTooltipItem(
                                      '${isPreTest ? "Pre-test" : "Exam #${spot.x.toInt() + 1}"}\n${spot.y.toStringAsFixed(1)}%',
                                      const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        height: 1.4,
                                      ),
                                    );
                                  }).toList();
                                },
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Improvement Indicator
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: improvement >= 0 
                              ? const Color(0xFF4CAF50).withValues(alpha: 0.1)
                              : const Color(0xFFFF9800).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: improvement >= 0
                                ? const Color(0xFF4CAF50).withValues(alpha: 0.3)
                                : const Color(0xFFFF9800).withValues(alpha: 0.3),
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              improvement >= 0 ? Icons.celebration_rounded : Icons.trending_down_rounded,
                              color: improvement >= 0 ? const Color(0xFF4CAF50) : const Color(0xFFFF9800),
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                improvement >= 0
                                    ? "Great! +${improvement.toStringAsFixed(1)}% improvement"
                                    : "Keep going! ${improvement.toStringAsFixed(1)}% gap",
                                style: TextStyle(
                                  color: improvement >= 0 ? const Color(0xFF4CAF50) : const Color(0xFFFF9800),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompactLegend(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 24,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[700],
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildMobileStatCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.25),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              color: color,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey[700],
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }
}