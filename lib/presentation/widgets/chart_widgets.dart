import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/constants/categories.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../domain/entities/financial_statistics.dart';

/// Grafik batang perbandingan pemasukan dan pengeluaran per bulan dengan tooltip interaktif.
class IncomeExpenseBarChart extends StatelessWidget {
  final List<MonthlyStat> monthlyStats;

  const IncomeExpenseBarChart({super.key, required this.monthlyStats});

  @override
  Widget build(BuildContext context) {
    if (monthlyStats.isEmpty) {
      return const SizedBox(
        height: 200,
        child: Center(child: Text('Belum ada data grafik untuk periode ini')),
      );
    }

    double maxY = 0;
    for (final s in monthlyStats) {
      if (s.income > maxY) maxY = s.income;
      if (s.expense > maxY) maxY = s.expense;
    }
    if (maxY == 0) maxY = 100000;
    maxY = maxY * 1.18;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1.65,
          child: BarChart(
            BarChartData(
              maxY: maxY,
              alignment: BarChartAlignment.spaceAround,
              barTouchData: BarTouchData(
                enabled: true,
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) =>
                      isDark ? const Color(0xFF0F172A) : AppTheme.neutralDark,
                  tooltipBorderRadius: BorderRadius.circular(12),
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final label = rodIndex == 0 ? 'Masuk' : 'Keluar';
                    return BarTooltipItem(
                      '$label\n${CurrencyFormatter.format(rod.toY)}',
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                show: true,
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 44,
                    getTitlesWidget: (value, meta) {
                      if (value == 0 || value == maxY) return const SizedBox.shrink();
                      return Text(
                        CurrencyFormatter.formatCompact(value),
                        style: TextStyle(
                          fontSize: 10,
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index >= 0 && index < monthlyStats.length) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            monthlyStats[index].monthName,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (value) => FlLine(
                  color: isDark ? Colors.white10 : Colors.black12,
                  strokeWidth: 1,
                  dashArray: [4, 4],
                ),
              ),
              borderData: FlBorderData(show: false),
              barGroups: List.generate(monthlyStats.length, (i) {
                final item = monthlyStats[i];
                final rodWidth = monthlyStats.length > 6 ? 9.0 : 16.0;
                return BarChartGroupData(
                  x: i,
                  barsSpace: 5,
                  barRods: [
                    BarChartRodData(
                      toY: item.income,
                      color: AppTheme.incomeColor,
                      width: rodWidth,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                    ),
                    BarChartRodData(
                      toY: item.expense,
                      color: AppTheme.expenseColor,
                      width: rodWidth,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _ChartLegendDot(color: AppTheme.incomeColor, label: 'Pemasukan'),
            SizedBox(width: 18),
            _ChartLegendDot(color: AppTheme.expenseColor, label: 'Pengeluaran'),
          ],
        ),
      ],
    );
  }
}

/// Grafik garis tren pergerakan pemasukan dan pengeluaran selama beberapa bulan.
class FinancialTrendLineChart extends StatelessWidget {
  final List<MonthlyStat> stats;

  const FinancialTrendLineChart({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    if (stats.isEmpty) {
      return const SizedBox(
        height: 200,
        child: Center(child: Text('Belum ada data tren untuk periode ini')),
      );
    }

    double maxY = 0;
    for (final s in stats) {
      if (s.income > maxY) maxY = s.income;
      if (s.expense > maxY) maxY = s.expense;
    }
    if (maxY == 0) maxY = 100000;
    maxY = maxY * 1.18;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    final incomeSpots = List.generate(
      stats.length,
      (i) => FlSpot(i.toDouble(), stats[i].income),
    );
    final expenseSpots = List.generate(
      stats.length,
      (i) => FlSpot(i.toDouble(), stats[i].expense),
    );

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1.65,
          child: LineChart(
            LineChartData(
              maxY: maxY,
              minY: 0,
              lineTouchData: LineTouchData(
                enabled: true,
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) =>
                      isDark ? const Color(0xFF0F172A) : AppTheme.neutralDark,
                  tooltipBorderRadius: BorderRadius.circular(12),
                  getTooltipItems: (touchedSpots) {
                    return touchedSpots.map((spot) {
                      final isIncomeLine = spot.barIndex == 0;
                      return LineTooltipItem(
                        '${isIncomeLine ? 'Masuk' : 'Keluar'}: ${CurrencyFormatter.formatCompact(spot.y)}',
                        TextStyle(
                          color: isIncomeLine
                              ? const Color(0xFF6EE7B7)
                              : const Color(0xFFFDA4AF),
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      );
                    }).toList();
                  },
                ),
              ),
              titlesData: FlTitlesData(
                show: true,
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 44,
                    getTitlesWidget: (value, meta) {
                      if (value == 0 || value >= maxY) return const SizedBox.shrink();
                      return Text(
                        CurrencyFormatter.formatCompact(value),
                        style: TextStyle(
                          fontSize: 10,
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index >= 0 && index < stats.length) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            stats[index].monthName,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (value) => FlLine(
                  color: isDark ? Colors.white10 : Colors.black12,
                  strokeWidth: 1,
                  dashArray: [4, 4],
                ),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: incomeSpots,
                  isCurved: true,
                  color: AppTheme.incomeColor,
                  barWidth: 3.2,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: true),
                  belowBarData: BarAreaData(
                    show: true,
                    color: AppTheme.incomeColor.withValues(alpha: 0.12),
                  ),
                ),
                LineChartBarData(
                  spots: expenseSpots,
                  isCurved: true,
                  color: AppTheme.expenseColor,
                  barWidth: 3.2,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: true),
                  belowBarData: BarAreaData(
                    show: true,
                    color: AppTheme.expenseColor.withValues(alpha: 0.12),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _ChartLegendDot(color: AppTheme.incomeColor, label: 'Tren Masuk'),
            SizedBox(width: 18),
            _ChartLegendDot(color: AppTheme.expenseColor, label: 'Tren Keluar'),
          ],
        ),
      ],
    );
  }
}

/// Grafik donat distribusi kategori pengeluaran dengan interaksi sentuh.
class CategoryDonutChart extends StatefulWidget {
  final List<CategoryStat> categoryStats;

  const CategoryDonutChart({super.key, required this.categoryStats});

  @override
  State<CategoryDonutChart> createState() => _CategoryDonutChartState();
}

class _CategoryDonutChartState extends State<CategoryDonutChart> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    if (widget.categoryStats.isEmpty) {
      return Container(
        height: 170,
        alignment: Alignment.center,
        child: Text(
          'Belum ada pengeluaran di periode ini 🎉',
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey.shade400
                : Colors.grey.shade600,
          ),
        ),
      );
    }

    final topCategories = widget.categoryStats.take(6).toList();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        SizedBox(
          height: 205,
          child: PieChart(
            PieChartData(
              pieTouchData: PieTouchData(
                touchCallback: (event, response) {
                  setState(() {
                    if (!event.isInterestedForInteractions ||
                        response == null ||
                        response.touchedSection == null) {
                      _touchedIndex = -1;
                      return;
                    }
                    _touchedIndex = response.touchedSection!.touchedSectionIndex;
                  });
                },
              ),
              sectionsSpace: 3,
              centerSpaceRadius: 44,
              sections: List.generate(topCategories.length, (i) {
                final cat = topCategories[i];
                final isTouched = i == _touchedIndex;
                final color = AppCategories.getCategoryColor(cat.categoryName);
                return PieChartSectionData(
                  color: color,
                  value: cat.amount,
                  title: '${cat.percentage.toStringAsFixed(0)}%',
                  radius: isTouched ? 54 : 46,
                  titleStyle: TextStyle(
                    fontSize: isTouched ? 13 : 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: topCategories.map((cat) {
            final color = AppCategories.getCategoryColor(cat.categoryName);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: isDark ? 0.16 : 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${cat.categoryName} • ${CurrencyFormatter.formatCompact(cat.amount)}',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _ChartLegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _ChartLegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
