// File: lib/frontend/contens/violation_chart.dart
// VERSI FIX: Menampilkan TITIK (DOTS) pada setiap hari.

// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';

class ViolationChart extends StatelessWidget {
  final List<FlSpot> spots;
  final List<String> bottomTitles;
  final double maxY;

  const ViolationChart({
    super.key,
    required this.spots,
    required this.bottomTitles,
    required this.maxY,
  });

  @override
  Widget build(BuildContext context) {
    // Hitung batas X dinamis agar garis pas
    double dynamicMaxX = bottomTitles.isNotEmpty ? (bottomTitles.length - 1).toDouble() : 6;

    return AspectRatio(
      aspectRatio: 1.7,
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.only(right: 24, left: 12, top: 24, bottom: 12),
          child: spots.isEmpty
              ? const Center(child: Text("Belum ada data grafik."))
              : LineChart(
                  LineChartData(
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: true,
                      horizontalInterval: 5, // Jarak garis mendatar
                      getDrawingHorizontalLine: (value) => FlLine(
                        color: colorAccent.withOpacity(0.2),
                        strokeWidth: 1,
                      ),
                      getDrawingVerticalLine: (value) => FlLine(
                        color: colorAccent.withOpacity(0.1),
                        strokeWidth: 1,
                      ),
                    ),
                    titlesData: FlTitlesData(
                      show: true,
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 30,
                          interval: 1,
                          getTitlesWidget: bottomTitleWidgets,
                        ),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 32,
                          interval: 5,
                          getTitlesWidget: leftTitleWidgets,
                        ),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    minX: 0,
                    maxX: dynamicMaxX,
                    minY: 0,
                    maxY: maxY,
                    lineBarsData: [
                      LineChartBarData(
                        spots: spots,
                        isCurved: true, // Garis melengkung
                        curveSmoothness: 0.35,
                        color: colorPrimary,
                        barWidth: 3,
                        isStrokeCapRound: true,
                        
                        // --- BAGIAN INI YANG MENAMPILKAN TITIK ---
                        dotData: FlDotData(
                          show: true, 
                          getDotPainter: (spot, percent, barData, index) {
                            return FlDotCirclePainter(
                              radius: 4,
                              color: Colors.white, // Tengah putih
                              strokeWidth: 2,
                              strokeColor: colorPrimary, // Pinggir biru
                            );
                          },
                        ),
                        // -----------------------------------------

                        belowBarData: BarAreaData(
                          show: true,
                          gradient: LinearGradient(
                            colors: [
                              colorPrimary.withOpacity(0.3),
                              colorPrimary.withOpacity(0.0),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget bottomTitleWidgets(double value, TitleMeta meta) {
    const style = TextStyle(
      fontWeight: FontWeight.bold,
      fontSize: 11,
      color: Colors.grey,
    );
    
    int index = value.toInt();
    String text;
    if (index >= 0 && index < bottomTitles.length) {
      text = bottomTitles[index];
    } else {
      text = '';
    }

    return SideTitleWidget(
      meta: meta,
      child: Text(text, style: style),
    );
  }

  Widget leftTitleWidgets(double value, TitleMeta meta) {
    const style = TextStyle(
      fontWeight: FontWeight.bold,
      fontSize: 11,
      color: Colors.grey,
    );
    return Text(value.toInt().toString(), style: style, textAlign: TextAlign.left);
  }
}