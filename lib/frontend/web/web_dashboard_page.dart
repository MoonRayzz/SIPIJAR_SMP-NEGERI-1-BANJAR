// File: lib/frontend/web/web_dashboard_page.dart
// VERSI 2.1 (PERBAIKAN ALIGNMENT PDF)
// 1. (V2.0) Implementasi TabBar untuk "Rekapitulasi" dan "Analisis".
// 2. (V2.1) Memperbaiki masalah alignment gambar di PDF.
// 3. (V2.1) Menambahkan `alignment: pw.Alignment.center`
//    LANGSUNG ke widget `pw.Image` di dalam `_generatePdf`
//    untuk memastikan gambar rata tengah di dalam selnya.

import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'web_analysis_page.dart'; // Import halaman Analisis

class WebDashboardPage extends StatefulWidget {
  const WebDashboardPage({super.key});
  @override
  State<WebDashboardPage> createState() => _WebDashboardPageState();
}

class _WebDashboardPageState extends State<WebDashboardPage>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<DocumentSnapshot> _reports = [];
  bool _isLoading = true;
  String _filterType = 'Semua';
  final TextEditingController _filterController = TextEditingController();

  pw.Font? _pdfFont;
  pw.Font? _pdfBoldFont;

  List<String> _allStudentNames = [];
  List<String> _allClassNames = [];

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    _fetchReports();
    _loadPdfFonts();
    _fetchAllStudentsAndClassesForDropdown();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _filterController.dispose();
    super.dispose();
  }

  Future<void> _fetchAllStudentsAndClassesForDropdown() async {
    final reportSnapshot =
        await _firestore.collection('violation_reports').get();
    if (reportSnapshot.docs.isNotEmpty) {
      final studentNames = reportSnapshot.docs
          .map((doc) => doc['studentName'] as String)
          .toSet()
          .toList();
      final classNames = reportSnapshot.docs
          .map((doc) => doc['className'] as String)
          .toSet()
          .toList();
      studentNames.sort();
      classNames.sort();
      if (mounted) {
        setState(() {
          _allStudentNames = studentNames;
          _allClassNames = classNames;
        });
      }
    }
  }

  Future<void> _loadPdfFonts() async {
    _pdfFont = await PdfGoogleFonts.nunitoRegular();
    _pdfBoldFont = await PdfGoogleFonts.nunitoBold();
  }

  Future<void> _fetchReports() async {
    setState(() => _isLoading = true);
    try {
      Query query = _firestore.collection('violation_reports');
      final filterText = _filterController.text.trim();

      if (filterText.isNotEmpty && _filterType != 'Semua') {
        String fieldToSearch = '';
        if (_filterType == 'Siswa') {
          fieldToSearch = 'studentName';
        } else if (_filterType == 'Kelas') {
          fieldToSearch = 'className';
        }

        query = query
            .where(fieldToSearch, isGreaterThanOrEqualTo: filterText)
            .where(fieldToSearch, isLessThan: '$filterText\uf8ff')
            .orderBy(fieldToSearch)
            .orderBy('violationDate', descending: true);
      } else {
        query = query.orderBy('violationDate', descending: true);
      }

      final snapshot = await query.get();
      if (mounted) {
        setState(() {
          _reports = snapshot.docs;
        });
      }
    } catch (e) {
      print("Error fetching reports: $e");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _resetFilter() {
    _filterController.clear();
    setState(() => _filterType = 'Semua');
    _fetchReports();
  }

  // --- FUNGSI DENGAN PERBAIKAN ALIGNMENT PDF ---
  Future<void> _generatePdf(
      {required List<DocumentSnapshot> dataToPrint,
      required String reportTitle}) async {
    final pdf = pw.Document();
    final logoImage = pw.MemoryImage(
        (await rootBundle.load('assets/images/LOGO.png'))
            .buffer
            .asUint8List());

    pw.Widget _buildHeaderCell(String text) {
      return pw.Padding(
        padding: const pw.EdgeInsets.all(5),
        child: pw.Text(text,
            style: pw.TextStyle(
                font: _pdfBoldFont,
                fontWeight: pw.FontWeight.bold,
                fontSize: 10),
            textAlign: pw.TextAlign.center),
      );
    }

    pw.Widget _buildCell(String text,
        {pw.TextAlign align = pw.TextAlign.left}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.all(4),
        child: pw.Text(text,
            style: pw.TextStyle(font: _pdfFont, fontSize: 9), textAlign: align),
      );
    }

    const int rowsPerPage = 10;
    List<List<DocumentSnapshot>> chunkedReports = [];
    for (var i = 0; i < dataToPrint.length; i += rowsPerPage) {
      chunkedReports.add(dataToPrint.sublist(
          i,
          i + rowsPerPage > dataToPrint.length
              ? dataToPrint.length
              : i + rowsPerPage));
    }

    for (var chunk in chunkedReports) {
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.legal.landscape,
          header: (context) =>
              _buildPdfHeader(logoImage, _pdfBoldFont!, reportTitle),
          build: (context) => [
            pw.Table(
              border: pw.TableBorder.all(),
              columnWidths: const {
                0: pw.FlexColumnWidth(1.5), 1: pw.FlexColumnWidth(2.5),
                2: pw.FlexColumnWidth(1), 3: pw.FlexColumnWidth(3),
                4: pw.FlexColumnWidth(0.8), 5: pw.FlexColumnWidth(2),
                6: pw.FlexColumnWidth(1.5),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  verticalAlignment: pw.TableCellVerticalAlignment.middle,
                  children: [
                    _buildHeaderCell('Tanggal'), _buildHeaderCell('Nama Siswa'),
                    _buildHeaderCell('Kelas'), _buildHeaderCell('Pelanggaran'),
                    _buildHeaderCell('Poin'), _buildHeaderCell('Pelapor'),
                    _buildHeaderCell('Gambar'),
                  ],
                ),
                ...chunk.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final date = (data['violationDate'] as Timestamp).toDate();
                  final formattedDate =
                      DateFormat('dd-MM-yy HH:mm').format(date);
                  final photoBase64 = data['photoBase64'] as String?;
                  pw.Widget imageWidget;
                  try {
                    if (photoBase64 != null && photoBase64.isNotEmpty) {
                      // --- PERBAIKAN DI SINI (V2.1) ---
                      imageWidget = pw.Image(
                          pw.MemoryImage(base64Decode(photoBase64)),
                          fit: pw.BoxFit.contain,
                          alignment: pw.Alignment.center, // <-- FIX BARU
                      );
                      // --- AKHIR PERBAIKAN ---
                    } else {
                      imageWidget = pw.Center(
                          child:
                              pw.Text('N/A', style: pw.TextStyle(font: _pdfFont)));
                    }
                  } catch (e) {
                    imageWidget = pw.Center(
                        child: pw.Text('Error',
                            style: pw.TextStyle(font: _pdfFont)));
                  }
                  return pw.TableRow(
                      verticalAlignment: pw.TableCellVerticalAlignment.middle,
                      children: [
                        _buildCell(formattedDate, align: pw.TextAlign.center),
                        _buildCell(data['studentName'] ?? ''),
                        _buildCell(data['className'] ?? '',
                            align: pw.TextAlign.center),
                        _buildCell(data['violationDescription'] ?? ''),
                        _buildCell(data['violationPoints']?.toString() ?? '0',
                            align: pw.TextAlign.center),
                        _buildCell(data['reportingTeacherName'] ?? ''),
                        pw.Container(
                          height: 50,
                          padding: const pw.EdgeInsets.all(2),
                          alignment: pw.Alignment.center, // Fix lama (tidak masalah)
                          child: imageWidget,
                        ),
                      ]);
                }).toList(),
              ],
            ),
          ],
        ),
      );
    }
    await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save());
  }
  // --- AKHIR FUNGSI YANG DIPERBAIKI ---


  pw.Widget _buildPdfHeader(pw.MemoryImage logo, pw.Font font, String title) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 20),
      child: pw.Row(
        children: [
          pw.Image(logo, width: 50, height: 50),
          pw.SizedBox(width: 10),
          pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Rekapitulasi Data Pelanggaran SIPIJAR',
                    style: pw.TextStyle(
                        font: font,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold)),
                pw.Text(title, style: pw.TextStyle(font: font, fontSize: 14)),
              ])
        ],
      ),
    );
  }

  void _showPrintOptionsDialog() {
    String? selectedStudent =
        _allStudentNames.isNotEmpty ? _allStudentNames.first : null;
    String? selectedClass =
        _allClassNames.isNotEmpty ? _allClassNames.first : null;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Opsi Cetak/Unduh PDF'),
              content: SingleChildScrollView(
                child: ListBody(
                  children: <Widget>[
                    ElevatedButton.icon(
                      icon: const Icon(Icons.table_rows_outlined),
                      label: const Text('Cetak Data yang Tampil Saat Ini'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        _generatePdf(
                            dataToPrint: _reports,
                            reportTitle:
                                'Laporan Sesuai Filter: ${_filterController.text}');
                      },
                    ),
                    const Divider(height: 30),
                    const Text('Cetak Laporan Lengkap per Siswa:'),
                    DropdownButton<String>(
                      value: selectedStudent,
                      isExpanded: true,
                      items: _allStudentNames
                          .map((name) =>
                              DropdownMenuItem(value: name, child: Text(name)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedStudent = val);
                        }
                      },
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        if (selectedStudent != null) {
                          Navigator.of(context).pop();
                          var snapshot = await _firestore
                              .collection('violation_reports')
                              .where('studentName', isEqualTo: selectedStudent)
                              .get();
                          _generatePdf(
                              dataToPrint: snapshot.docs,
                              reportTitle:
                                  'Laporan Lengkap Siswa: $selectedStudent');
                        }
                      },
                      child: const Text('Cetak Laporan Siswa Ini'),
                    ),
                    const Divider(height: 30),
                    const Text('Cetak Laporan Lengkap per Kelas:'),
                    DropdownButton<String>(
                      value: selectedClass,
                      isExpanded: true,
                      items: _allClassNames
                          .map((name) =>
                              DropdownMenuItem(value: name, child: Text(name)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedClass = val);
                        }
                      },
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        if (selectedClass != null) {
                          Navigator.of(context).pop();
                          var snapshot = await _firestore
                              .collection('violation_reports')
                              .where('className', isEqualTo: selectedClass)
                              .get();
                          _generatePdf(
                              dataToPrint: snapshot.docs,
                              reportTitle:
                                  'Laporan Lengkap Kelas: $selectedClass');
                        }
                      },
                      child: const Text('Cetak Laporan Kelas Ini'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Batal'))
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildRekapitulasiView() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        children: [
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  DropdownButton<String>(
                    value: _filterType,
                    items: ['Semua', 'Siswa', 'Kelas']
                        .map((String value) => DropdownMenuItem<String>(
                            value: value, child: Text(value)))
                        .toList(),
                    onChanged: (newValue) {
                      if (newValue != null) {
                        setState(() => _filterType = newValue);
                      }
                    },
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                        controller: _filterController,
                        decoration: const InputDecoration(
                            labelText: 'Masukkan Nama Siswa atau Kelas',
                            border: OutlineInputBorder())),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton.icon(
                      icon: const Icon(Icons.search),
                      label: const Text('Cari'),
                      onPressed: _fetchReports,
                      style: ElevatedButton.styleFrom(
                          backgroundColor: colorPrimary,
                          foregroundColor: Colors.white)),
                  const SizedBox(width: 8),
                  OutlinedButton(
                      onPressed: _resetFilter, child: const Text('Reset')),
                  const SizedBox(width: 16),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.print),
                    label: const Text('Cetak/Unduh'),
                    onPressed: _reports.isEmpty ? null : _showPrintOptionsDialog,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _reports.isEmpty
                    ? const Center(
                        child: Text('Tidak ada data yang ditemukan.'))
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          if (constraints.maxWidth > 600) {
                            return _buildDesktopLayout(_reports);
                          } else {
                            return _buildMobileLayout(_reports);
                          }
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileLayout(List<DocumentSnapshot> reports) {
    return ListView.builder(
      itemCount: reports.length,
      itemBuilder: (context, index) {
        final doc = reports[index];
        final data = doc.data() as Map<String, dynamic>;
        final date = (data['violationDate'] as Timestamp).toDate();
        final formattedDate = DateFormat('dd MMM yyyy', 'id_ID').format(date);

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListTile(
            contentPadding: const EdgeInsets.all(12),
            title: Text(data['studentName'] ?? 'Nama Siswa Tidak Ada',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text('Kelas: ${data['className'] ?? ''}'),
                Text('Pelanggaran: ${data['violationDescription'] ?? ''}'),
                Text('Tanggal: $formattedDate'),
              ],
            ),
            trailing: CircleAvatar(
              backgroundColor: colorPrimary,
              child: Text(
                data['violationPoints']?.toString() ?? '0',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDesktopLayout(List<DocumentSnapshot> reports) {
    return SingleChildScrollView(
      child: DataTable(
        headingRowColor: MaterialStateColor.resolveWith(
            (states) => colorAccent.withOpacity(0.2)),
        border: TableBorder.all(
            color: Colors.grey.shade300,
            borderRadius: BorderRadius.circular(8)),
        columns: const [
          DataColumn(
              label:
                  Text('Tanggal', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(
              label: Text('Nama Siswa',
                  style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(
              label:
                  Text('Kelas', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(
              label: Text('Pelanggaran',
                  style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(
              label:
                  Text('Poin', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(
              label:
                  Text('Pelapor', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(
              label:
                  Text('Gambar', style: TextStyle(fontWeight: FontWeight.bold))),
        ],
        rows: reports.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final date = (data['violationDate'] as Timestamp).toDate();
          final formattedDate = DateFormat('dd MMM yyyy', 'id_ID').format(date);
          final photoBase64 = data['photoBase64'] as String?;
          return DataRow(cells: [
            DataCell(Text(formattedDate)),
            DataCell(Text(data['studentName'] ?? '')),
            DataCell(Text(data['className'] ?? '')),
            DataCell(Text(data['violationDescription'] ?? '')),
            DataCell(Text(data['violationPoints']?.toString() ?? '0')),
            DataCell(Text(data['reportingTeacherName'] ?? '')),
            DataCell((photoBase64 != null && photoBase64.isNotEmpty)
                ? Image.memory(base64Decode(photoBase64),
                    width: 50, height: 50, fit: BoxFit.cover)
                : const Text('N/A', style: TextStyle(color: Colors.grey))),
          ]);
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('SIPIJAR - Dashboard Web',
            style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.table_view_rounded), text: 'Rekapitulasi'),
            Tab(icon: Icon(Icons.analytics_rounded), text: 'Analisis'),
          ],
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildRekapitulasiView(), // Halaman 1 (Yang lama)
          const WebAnalysisPage(), // Halaman 2 (Yang baru)
        ],
      ),
    );
  }
}