import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../domain/entities/financial_statistics.dart';
import '../services/pdf_report_service.dart';
import '../widgets/state_views.dart';

/// Halaman pratinjau dan ekspor dokumen laporan PDF untuk periode tertentu.
class PdfPreviewPage extends StatelessWidget {
  final PeriodStatistics statistics;

  const PdfPreviewPage({super.key, required this.statistics});

  @override
  Widget build(BuildContext context) {
    final fileName = PdfReportService.getReportFileName(statistics);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Laporan: ${statistics.periodTitle}',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
      ),
      body: PdfPreview(
        build: (format) => PdfReportService.generateReport(statistics),
        pdfFileName: fileName,
        allowPrinting: true,
        allowSharing: true,
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        loadingWidget: const AppLoadingView(
          message: 'Sebentar ya, lagi nyiapin laporan PDF kamu...',
        ),
        onError: (context, error) {
          return AppErrorView(
            title: 'Gagal membuat dokumen PDF',
            message: '$error',
          );
        },
      ),
    );
  }
}
