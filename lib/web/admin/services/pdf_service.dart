// File: lib/web/admin/services/pdf_service.dart
// ignore_for_file: unnecessary_to_list_in_spreads, avoid_print, unnecessary_type_check

import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfService {
  
  static Future<bool> showLegalSizeWarning(BuildContext context) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.print_rounded, color: Colors.blue),
            SizedBox(width: 10),
            Text("Penting: Ukuran Kertas"),
          ],
        ),
        content: const Text(
          "Harap menggunakan kertas berukuran LEGAL agar data bisa dilihat dengan jelas dan tidak terpotong.",
          style: TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false), 
            child: const Text("Batal"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true), 
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
            child: const Text("Saya Mengerti, Lanjut Cetak"),
          ),
        ],
      ),
    ) ?? false;
  }

  static Future<void> generatePdf({
    required List<DocumentSnapshot> dataToPrint,
    required String reportTitle,
  }) async {
    try {
      final pdf = pw.Document();
      
      final fontRegular = await PdfGoogleFonts.nunitoRegular();
      final fontBold = await PdfGoogleFonts.nunitoBold();
      final logoImage = pw.MemoryImage(
        (await rootBundle.load('assets/images/LOGO.png')).buffer.asUint8List(),
      );

      // PRE-FETCH IMAGES DARI SPLIT COLLECTION SECARA ASYNC
      Map<String, String> resolvedPhotos = {};
      int totalPointsAll = 0;

      for (var doc in dataToPrint) {
        final data = doc.data() as Map<String, dynamic>;
        totalPointsAll += (data['violationPoints'] as num?)?.toInt() ?? 0;
        
        final String? legacyBase64 = data['photoBase64'];
        final bool hasPhotoFlag = data['hasPhoto'] ?? false;

        if (legacyBase64 != null && legacyBase64.isNotEmpty) {
          resolvedPhotos[doc.id] = legacyBase64;
        } else if (hasPhotoFlag) {
          try {
            final photoSnap = await FirebaseFirestore.instance.collection('violation_photos').doc(doc.id).get();
            if (photoSnap.exists) {
              // Menghapus 'as Map<String, dynamic>?' karena menyebabkan warning unnecessary cast
              final photoData = photoSnap.data(); 
              if (photoData != null && photoData is Map<String, dynamic>) {
                final splitBase64 = photoData['photoBase64'];
                if (splitBase64 != null && splitBase64.isNotEmpty) {
                  resolvedPhotos[doc.id] = splitBase64;
                }
              }
            }
          } catch (e) {
            print("Gagal memuat foto untuk ID ${doc.id}: $e");
          }
        }
      }

      pw.Widget buildHeaderCell(String text) {
        return pw.Padding(
          padding: const pw.EdgeInsets.all(5),
          child: pw.Text(text, style: pw.TextStyle(font: fontBold, fontWeight: pw.FontWeight.bold, fontSize: 10), textAlign: pw.TextAlign.center),
        );
      }

      pw.Widget buildCell(String text, {pw.TextAlign align = pw.TextAlign.left, bool isBold = false}) {
        return pw.Padding(
          padding: const pw.EdgeInsets.all(4),
          child: pw.Text(
            text,
            style: pw.TextStyle(font: isBold ? fontBold : fontRegular, fontSize: 9, fontWeight: isBold ? pw.FontWeight.bold : null),
            textAlign: align,
          ),
        );
      }

      pw.Widget buildPdfHeader(pw.MemoryImage logo, pw.Font font, String title) {
        return pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 20),
          child: pw.Row(
            children: [
              pw.Image(logo, height: 40), // Ukuran logo disesuaikan karena melebar
              pw.SizedBox(width: 15),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Rekapitulasi Data Pelanggaran', style: pw.TextStyle(font: font, fontSize: 18, fontWeight: pw.FontWeight.bold)),
                  pw.Text(title, style: pw.TextStyle(font: font, fontSize: 14)),
                  pw.SizedBox(height: 4),
                  pw.Text('Dicetak pada: ${DateFormat('dd MMMM yyyy, HH:mm', 'id_ID').format(DateTime.now())}', 
                    style: pw.TextStyle(font: fontRegular, fontSize: 10, color: PdfColors.grey700)),
                ],
              )
            ],
          ),
        );
      }

      const int rowsPerPage = 10;
      List<List<DocumentSnapshot>> chunkedReports = [];
      for (var i = 0; i < dataToPrint.length; i += rowsPerPage) {
        chunkedReports.add(dataToPrint.sublist(i, i + rowsPerPage > dataToPrint.length ? dataToPrint.length : i + rowsPerPage));
      }

      // BUILD HALAMAN PDF
      for (int i = 0; i < chunkedReports.length; i++) {
        var chunk = chunkedReports[i];
        bool isLastPage = (i == chunkedReports.length - 1);

        pdf.addPage(
          pw.MultiPage(
            pageFormat: PdfPageFormat.legal.landscape, 
            margin: const pw.EdgeInsets.all(20),
            header: (context) => buildPdfHeader(logoImage, fontBold, reportTitle),
            build: (context) => [
              pw.Table(
                border: pw.TableBorder.all(),
                columnWidths: const {
                  0: pw.FlexColumnWidth(1.5), 1: pw.FlexColumnWidth(2.5), 2: pw.FlexColumnWidth(1), 
                  3: pw.FlexColumnWidth(3), 4: pw.FlexColumnWidth(0.8), 5: pw.FlexColumnWidth(2), 6: pw.FlexColumnWidth(1.5),
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    verticalAlignment: pw.TableCellVerticalAlignment.middle,
                    children: [
                      buildHeaderCell('Tanggal'), buildHeaderCell('Nama Siswa'), buildHeaderCell('Kelas'),
                      buildHeaderCell('Pelanggaran'), buildHeaderCell('Poin'), buildHeaderCell('Pelapor'), buildHeaderCell('Gambar'),
                    ],
                  ),
                  ...chunk.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final date = (data['violationDate'] as Timestamp).toDate();
                    final formattedDate = DateFormat('dd-MM-yy HH:mm', 'id_ID').format(date);
                    
                    final photoBase64 = resolvedPhotos[doc.id];
                    
                    pw.Widget imageWidget;
                    if (photoBase64 != null && photoBase64.isNotEmpty) {
                      try {
                        imageWidget = pw.Image(pw.MemoryImage(base64Decode(photoBase64)), fit: pw.BoxFit.contain, alignment: pw.Alignment.center);
                      } catch (e) { 
                        imageWidget = pw.Center(child: pw.Text('Error', style: pw.TextStyle(font: fontRegular))); 
                      }
                    } else {
                      imageWidget = pw.Center(child: pw.Text('N/A', style: pw.TextStyle(font: fontRegular)));
                    }

                    return pw.TableRow(
                      verticalAlignment: pw.TableCellVerticalAlignment.middle,
                      children: [
                        buildCell(formattedDate, align: pw.TextAlign.center),
                        buildCell(data['studentName'] ?? ''),
                        buildCell(data['className'] ?? '', align: pw.TextAlign.center),
                        buildCell(data['violationDescription'] ?? ''),
                        buildCell(data['violationPoints']?.toString() ?? '0', align: pw.TextAlign.center),
                        buildCell(data['reportingTeacherName'] ?? ''),
                        pw.Container(height: 50, padding: const pw.EdgeInsets.all(2), alignment: pw.Alignment.center, child: imageWidget),
                      ],
                    );
                  }).toList(),

                  if (isLastPage)
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                      children: [
                        buildCell('', align: pw.TextAlign.center),
                        buildCell('', align: pw.TextAlign.center),
                        buildCell('', align: pw.TextAlign.center),
                        buildCell('TOTAL POIN KESELURUHAN', align: pw.TextAlign.right, isBold: true),
                        buildCell('$totalPointsAll', align: pw.TextAlign.center, isBold: true),
                        buildCell('', align: pw.TextAlign.center),
                        buildCell('', align: pw.TextAlign.center),
                      ],
                    ),
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text("Halaman ${i + 1} dari ${chunkedReports.length}", style: pw.TextStyle(font: fontRegular, fontSize: 8)),
              ),
            ],
          ),
        );
      }

      // PRINT PDF
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
        name: 'Rekap_Pelanggaran_SIPIJAR.pdf',
        format: PdfPageFormat.legal.landscape, 
      );

    } catch (e) {
      print("Kesalahan saat memproses PDF: $e");
    }
  }
}