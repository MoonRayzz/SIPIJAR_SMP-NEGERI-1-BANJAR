// File: lib/frontend/web/web_dashboard_page.dart
// VERSI 3.3 (FITUR NOTIFIKASI CERDAS)
// 1. Menambahkan Ikon Notifikasi (Lonceng) di AppBar.
// 2. Menghitung siswa dengan poin >= 21 secara otomatis.
// 3. Menampilkan Badge jumlah siswa bermasalah.
// 4. Klik notifikasi -> Auto Filter ke siswa tersebut.

import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'web_analysis_page.dart';

class WebDashboardPage extends StatefulWidget {
  const WebDashboardPage({super.key});
  @override
  State<WebDashboardPage> createState() => _WebDashboardPageState();
}

class _WebDashboardPageState extends State<WebDashboardPage>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Data mentah dari Firestore (Semua laporan yang sesuai filter)
  List<DocumentSnapshot> _rawReports = [];
  
  // Data yang sudah dikelompokkan per siswa
  Map<String, List<DocumentSnapshot>> _groupedReports = {};
  
  // DATA NOTIFIKASI (Siswa dengan poin >= 21)
  // List Map: { 'name': String, 'class': String, 'totalPoints': int, 'level': int }
  List<Map<String, dynamic>> _alertStudents = [];

  bool _isLoading = true;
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
    _fetchReports(); // Load awal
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
    final reportSnapshot = await _firestore.collection('violation_reports').get();
    if (reportSnapshot.docs.isNotEmpty) {
      final studentNames = reportSnapshot.docs
          .map((doc) => doc['studentName'] as String).toSet().toList();
      final classNames = reportSnapshot.docs
          .map((doc) => doc['className'] as String).toSet().toList();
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

  // --- LOGIKA FETCH & NOTIFIKASI ---
  Future<void> _fetchReports() async {
    setState(() => _isLoading = true);
    try {
      final filterText = _filterController.text.trim();
      List<DocumentSnapshot> searchResults = [];

      // A. LOGIKA PENCARIAN (Sama seperti V3.2)
      if (filterText.isNotEmpty) {
        String searchLower = filterText.toLowerCase();
        final studentQuery = _firestore.collection('violation_reports')
            .where('studentName_lowercase', isGreaterThanOrEqualTo: searchLower)
            .where('studentName_lowercase', isLessThan: '$searchLower\uf8ff');
        final classQuery = _firestore.collection('violation_reports')
            .where('className', isGreaterThanOrEqualTo: filterText)
            .where('className', isLessThan: '$filterText\uf8ff');

        final results = await Future.wait([studentQuery.get(), classQuery.get()]);
        final studentDocs = results[0].docs;
        final classDocs = results[1].docs;

        Map<String, DocumentSnapshot> uniqueDocs = {};
        for (var doc in studentDocs) uniqueDocs[doc.id] = doc;
        for (var doc in classDocs) uniqueDocs[doc.id] = doc;

        searchResults = uniqueDocs.values.toList();
        searchResults.sort((a, b) {
          Timestamp t1 = a['violationDate'] as Timestamp;
          Timestamp t2 = b['violationDate'] as Timestamp;
          return t2.compareTo(t1);
        });
      } else {
        final snapshot = await _firestore.collection('violation_reports')
            .orderBy('violationDate', descending: true).get();
        searchResults = snapshot.docs;
      }
      
      // B. PROSES GROUPING
      Map<String, List<DocumentSnapshot>> grouped = {};
      for (var doc in searchResults) {
        final data = doc.data() as Map<String, dynamic>;
        final name = data['studentName'] ?? 'Tanpa Nama';
        if (!grouped.containsKey(name)) grouped[name] = [];
        grouped[name]!.add(doc);
      }

      // C. HITUNG NOTIFIKASI (Hanya jika sedang tidak memfilter/Initial Load)
      // Tujuannya agar notifikasi mencakup SELURUH siswa, bukan cuma yang dicari.
      if (filterText.isEmpty) {
        _calculateAlerts(grouped);
      }

      if (mounted) {
        setState(() {
          _rawReports = searchResults;
          _groupedReports = grouped;
          _isLoading = false;
        });
      }
    } catch (e) {
      print("Error fetching reports: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- LOGIKA HITUNG ALERT (Kelipatan 21) ---
  void _calculateAlerts(Map<String, List<DocumentSnapshot>> allGroupedData) {
    List<Map<String, dynamic>> alerts = [];

    allGroupedData.forEach((studentName, reports) {
      int total = 0;
      String className = '';
      
      for (var doc in reports) {
        final data = doc.data() as Map<String, dynamic>;
        total += (data['violationPoints'] as num?)?.toInt() ?? 0;
        if (className.isEmpty) className = data['className'] ?? '';
      }

      // Aturan: Notifikasi muncul jika poin >= 21
      if (total >= 21) {
        // Level Alert: 21-41 (Level 1), 42-62 (Level 2), dst
        int level = (total / 21).floor(); 
        alerts.add({
          'name': studentName,
          'class': className,
          'totalPoints': total,
          'level': level,
        });
      }
    });

    // Urutkan dari poin tertinggi (Prioritas Penanganan)
    alerts.sort((a, b) => b['totalPoints'].compareTo(a['totalPoints']));

    _alertStudents = alerts;
  }

  // --- UI DIALOG NOTIFIKASI ---
  void _showNotificationDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: colorError),
              const SizedBox(width: 10),
              Text('Perhatian Siswa (${_alertStudents.length})'),
            ],
          ),
          content: SizedBox(
            width: 400, // Lebar dialog
            height: 400,
            child: _alertStudents.isEmpty
                ? const Center(child: Text("Tidak ada siswa yang mencapai batas poin."))
                : ListView.separated(
                    itemCount: _alertStudents.length,
                    separatorBuilder: (ctx, i) => const Divider(),
                    itemBuilder: (ctx, i) {
                      final student = _alertStudents[i];
                      final int level = student['level'];
                      
                      // Warna icon berdasarkan tingkat keparahan
                      Color levelColor = level == 1 ? Colors.orange : colorError;

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: levelColor.withOpacity(0.1),
                          child: Text('$level', style: TextStyle(color: levelColor, fontWeight: FontWeight.bold)),
                        ),
                        title: Text(student['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Kelas: ${student['class']}'),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: levelColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${student['totalPoints']} Poin',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                        onTap: () {
                          // FITUR PINTAR: Klik notif -> Filter di dashboard
                          Navigator.pop(context); // Tutup dialog
                          _filterController.text = student['name']; // Isi search
                          _fetchReports(); // Jalankan search
                        },
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
          ],
        );
      },
    );
  }

  void _resetFilter() {
    _filterController.clear();
    _fetchReports();
  }

  // --- PDF GENERATOR (Tidak Berubah) ---
  Future<void> _generatePdf(
      {required List<DocumentSnapshot> dataToPrint,
      required String reportTitle}) async {
    final pdf = pw.Document();
    final logoImage = pw.MemoryImage(
        (await rootBundle.load('assets/images/LOGO.png')).buffer.asUint8List());

    pw.Widget _buildHeaderCell(String text) {
      return pw.Padding(
        padding: const pw.EdgeInsets.all(5),
        child: pw.Text(text,
            style: pw.TextStyle(font: _pdfBoldFont, fontWeight: pw.FontWeight.bold, fontSize: 10),
            textAlign: pw.TextAlign.center),
      );
    }

    pw.Widget _buildCell(String text, {pw.TextAlign align = pw.TextAlign.left}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.all(4),
        child: pw.Text(text, style: pw.TextStyle(font: _pdfFont, fontSize: 9), textAlign: align),
      );
    }

    const int rowsPerPage = 10;
    List<List<DocumentSnapshot>> chunkedReports = [];
    for (var i = 0; i < dataToPrint.length; i += rowsPerPage) {
      chunkedReports.add(dataToPrint.sublist(
          i, i + rowsPerPage > dataToPrint.length ? dataToPrint.length : i + rowsPerPage));
    }

    for (var chunk in chunkedReports) {
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.legal.landscape,
          header: (context) => _buildPdfHeader(logoImage, _pdfBoldFont!, reportTitle),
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
                  final formattedDate = DateFormat('dd-MM-yy HH:mm').format(date);
                  final photoBase64 = data['photoBase64'] as String?;
                  
                  pw.Widget imageWidget;
                  if (photoBase64 != null && photoBase64.isNotEmpty) {
                    imageWidget = pw.Image(
                        pw.MemoryImage(base64Decode(photoBase64)),
                        fit: pw.BoxFit.contain,
                        alignment: pw.Alignment.center);
                  } else {
                    imageWidget = pw.Center(child: pw.Text('N/A', style: pw.TextStyle(font: _pdfFont)));
                  }

                  return pw.TableRow(
                      verticalAlignment: pw.TableCellVerticalAlignment.middle,
                      children: [
                        _buildCell(formattedDate, align: pw.TextAlign.center),
                        _buildCell(data['studentName'] ?? ''),
                        _buildCell(data['className'] ?? '', align: pw.TextAlign.center),
                        _buildCell(data['violationDescription'] ?? ''),
                        _buildCell(data['violationPoints']?.toString() ?? '0', align: pw.TextAlign.center),
                        _buildCell(data['reportingTeacherName'] ?? ''),
                        pw.Container(
                          height: 50, padding: const pw.EdgeInsets.all(2),
                          alignment: pw.Alignment.center,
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
    await Printing.layoutPdf(onLayout: (PdfPageFormat format) async => pdf.save());
  }

  pw.Widget _buildPdfHeader(pw.MemoryImage logo, pw.Font font, String title) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 20),
      child: pw.Row(
        children: [
          pw.Image(logo, width: 50, height: 50),
          pw.SizedBox(width: 10),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('Rekapitulasi Data Pelanggaran SIPIJAR',
                style: pw.TextStyle(font: font, fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.Text(title, style: pw.TextStyle(font: font, fontSize: 14)),
          ])
        ],
      ),
    );
  }

  // --- DOWNLOAD DIALOG (Tidak Berubah) ---
  void _showPrintOptionsDialog() {
    String? selectedStudent = _allStudentNames.isNotEmpty ? _allStudentNames.first : null;
    String? selectedClass = _allClassNames.isNotEmpty ? _allClassNames.first : null;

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
                            dataToPrint: _rawReports, 
                            reportTitle: 'Laporan Sesuai Filter: ${_filterController.text}');
                      },
                    ),
                    const Divider(height: 30),
                    
                    const Text('Cetak Laporan Lengkap per Siswa:'),
                    DropdownButton<String>(
                      value: selectedStudent,
                      isExpanded: true,
                      items: _allStudentNames.map((name) => DropdownMenuItem(value: name, child: Text(name))).toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedStudent = val);
                      },
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        if (selectedStudent != null) {
                          Navigator.of(context).pop();
                          var snapshot = await _firestore.collection('violation_reports')
                              .where('studentName', isEqualTo: selectedStudent)
                              .orderBy('violationDate', descending: true)
                              .get();
                          _generatePdf(
                              dataToPrint: snapshot.docs,
                              reportTitle: 'Laporan Lengkap Siswa: $selectedStudent');
                        }
                      },
                      child: const Text('Cetak Laporan Siswa Ini'),
                    ),
                    const Divider(height: 30),

                    const Text('Cetak Laporan Lengkap per Kelas:'),
                    DropdownButton<String>(
                      value: selectedClass,
                      isExpanded: true,
                      items: _allClassNames.map((name) => DropdownMenuItem(value: name, child: Text(name))).toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedClass = val);
                      },
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        if (selectedClass != null) {
                          Navigator.of(context).pop();
                          var snapshot = await _firestore.collection('violation_reports')
                              .where('className', isEqualTo: selectedClass)
                              .orderBy('violationDate', descending: true)
                              .get();
                          _generatePdf(
                              dataToPrint: snapshot.docs,
                              reportTitle: 'Laporan Lengkap Kelas: $selectedClass');
                        }
                      },
                      child: const Text('Cetak Laporan Kelas Ini'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Batal'))
              ],
            );
          },
        );
      },
    );
  }

  // --- GROUPED LAYOUT (Tidak Berubah) ---
  Widget _buildGroupedLayout() {
    if (_groupedReports.isEmpty) {
      return const Center(child: Text('Tidak ada data yang ditemukan.'));
    }

    return ListView.builder(
      itemCount: _groupedReports.keys.length,
      itemBuilder: (context, index) {
        String studentName = _groupedReports.keys.elementAt(index);
        List<DocumentSnapshot> studentReports = _groupedReports[studentName]!;
        
        int totalPoints = 0;
        String className = '';
        for (var doc in studentReports) {
          final data = doc.data() as Map<String, dynamic>;
          totalPoints += (data['violationPoints'] as num?)?.toInt() ?? 0;
          if (className.isEmpty) className = data['className'] ?? '';
        }

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          elevation: 2,
          child: ExpansionTile(
            title: Text(studentName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            subtitle: Text('Kelas: $className'),
            trailing: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: totalPoints >= 20 ? colorError : colorPrimary,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$totalPoints',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: MaterialStateColor.resolveWith((states) => Colors.grey.shade100),
                  columns: const [
                    DataColumn(label: Text('Tanggal', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Pelanggaran', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Poin', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Pelapor', style: TextStyle(fontWeight: FontWeight.bold))),
                  ],
                  rows: studentReports.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final date = (data['violationDate'] as Timestamp).toDate();
                    final formattedDate = DateFormat('dd MMM yyyy', 'id_ID').format(date);
                    
                    return DataRow(cells: [
                      DataCell(Text(formattedDate)),
                      DataCell(Container(
                        width: 300, 
                        child: Text(data['violationDescription'] ?? '', overflow: TextOverflow.visible),
                      )),
                      DataCell(Text(data['violationPoints']?.toString() ?? '0')),
                      DataCell(Text(data['reportingTeacherName'] ?? '')),
                    ]);
                  }).toList(),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  // --- REKAPITULASI VIEW (Update: Ikon Notifikasi Ditambahkan) ---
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
                  Expanded(
                    child: TextField(
                        controller: _filterController,
                        decoration: const InputDecoration(
                            labelText: 'Cari Nama Siswa atau Kelas...',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.search),
                        ),
                        onSubmitted: (value) => _fetchReports(),
                    ),
                  ),
                  const SizedBox(width: 16),
                  
                  ElevatedButton(
                      onPressed: _fetchReports,
                      style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                          backgroundColor: colorPrimary, 
                          foregroundColor: Colors.white),
                      child: const Text('Cari'),    
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                      ),
                      onPressed: _resetFilter, 
                      child: const Text('Reset')
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.print),
                    label: const Text('Cetak/Unduh'),
                    onPressed: _rawReports.isEmpty ? null : _showPrintOptionsDialog,
                    style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                        backgroundColor: Colors.green, foregroundColor: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _buildGroupedLayout(), 
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('SIPIJAR - Dashboard Web', style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        actions: [
          // --- IKON NOTIFIKASI BARU ---
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications, color: Colors.white, size: 28),
                onPressed: _showNotificationDialog,
                tooltip: 'Siswa dalam pengawasan',
              ),
              if (_alertStudents.isNotEmpty)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${_alertStudents.length}',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
        ],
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
          _buildRekapitulasiView(),
          const WebAnalysisPage(),
        ],
      ),
    );
  }
}