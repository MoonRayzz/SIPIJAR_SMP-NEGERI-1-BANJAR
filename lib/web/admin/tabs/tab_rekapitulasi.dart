// File: lib/web/admin/tabs/tab_rekapitulasi.dart
// VERSI 3.3 (CUSTOM LOADING LOTTIE)
// Perbaikan:
// 1. Menggunakan GlobalLoader.show()/.hide() untuk animasi loading custom.
// 2. Menghapus CircularProgressIndicator bawaan.

// ignore_for_file: unnecessary_import, curly_braces_in_flow_control_structures, use_build_context_synchronously, deprecated_member_use, sized_box_for_whitespace, avoid_print

import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'package:sipijar/web/utils/global_loader.dart';
import '../services/pdf_service.dart';
import '../../utils/custom_pagination.dart'; 

class TabRekapitulasi extends StatefulWidget {
  const TabRekapitulasi({super.key});

  @override
  State<TabRekapitulasi> createState() => _TabRekapitulasiState();
}

class _TabRekapitulasiState extends State<TabRekapitulasi> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // State Data
  List<DocumentSnapshot> _allReports = []; 
  List<DocumentSnapshot> _filteredReports = []; 
  List<DocumentSnapshot> _paginatedReports = []; 
  Map<String, List<DocumentSnapshot>> _groupedReports = {};

  bool _isLoading = true;
  final TextEditingController _filterController = TextEditingController();

  List<String> _allStudentNames = [];
  List<String> _allClassNames = [];

  // State Pagination
  int _currentPage = 1;
  int _itemsPerPage = 10;

  @override
  void initState() {
    super.initState();
    _fetchAllReports(); 
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  // --- LOGIKA UTAMA: FETCH DENGAN CUSTOM LOADER ---
  Future<void> _fetchAllReports() async {
    // 1. TAMPILKAN CUSTOM LOADER (Lottie)
    GlobalLoader.show();
    
    // Set state lokal agar UI tabel kosong sementara (di belakang loader)
    if (mounted) setState(() => _isLoading = true);

    try {
      final snapshot = await _firestore
          .collection('violation_reports')
          .orderBy('violationDate', descending: true)
          .get();

      if (mounted) {
        setState(() {
          _allReports = snapshot.docs;
          _filteredReports = List.from(_allReports); 
          _isLoading = false;
          
          _updatePagination(); 
          _extractDropdownData(); 
        });
      }
    } catch (e) {
      print("Error fetching reports: $e");
      if (mounted) setState(() => _isLoading = false);
    } finally {
      // 2. SEMBUNYIKAN CUSTOM LOADER
      GlobalLoader.hide();
    }
  }

  // Fungsi Ekstrak Data untuk Dropdown
  void _extractDropdownData() {
    final sNames = _allReports
        .map((d) => (d.data() as Map<String, dynamic>)['studentName'] as String? ?? '')
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()..sort();
        
    final cNames = _allReports
        .map((d) => (d.data() as Map<String, dynamic>)['className'] as String? ?? '')
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()..sort();
    
    setState(() {
      _allStudentNames = sNames;
      _allClassNames = cNames;
    });
  }

  // Logika Filter Lokal
  void _applyFilter() {
    final keyword = _filterController.text.toLowerCase();
    setState(() {
      if (keyword.isEmpty) {
        _filteredReports = List.from(_allReports);
      } else {
        _filteredReports = _allReports.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final sName = (data['studentName'] ?? '').toString().toLowerCase();
          final sClass = (data['className'] ?? '').toString().toLowerCase();
          return sName.contains(keyword) || sClass.contains(keyword);
        }).toList();
      }
      _currentPage = 1; 
      _updatePagination();
    });
  }

  // Logika Slice Data (Pagination)
  void _updatePagination() {
    final int startIndex = (_currentPage - 1) * _itemsPerPage;
    final int endIndex = (startIndex + _itemsPerPage).clamp(0, _filteredReports.length);

    if (startIndex >= _filteredReports.length) {
      _paginatedReports = [];
    } else {
      _paginatedReports = _filteredReports.sublist(startIndex, endIndex);
    }
    
    _groupReports(_paginatedReports);
  }

  void _groupReports(List<DocumentSnapshot> reports) {
    Map<String, List<DocumentSnapshot>> grouped = {};
    for (var doc in reports) {
      final data = doc.data() as Map<String, dynamic>;
      final name = data['studentName'] ?? 'Tanpa Nama';
      if (!grouped.containsKey(name)) grouped[name] = [];
      grouped[name]!.add(doc);
    }
    _groupedReports = grouped;
  }

  void _resetFilter() {
    _filterController.clear();
    _fetchAllReports(); 
  }

  // --- DETAIL DIALOG ---
  void _showReportDetailDialog(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final String? legacyPhoto = data['photoBase64'];
    final bool hasPhotoFlag = data['hasPhoto'] ?? false;
    
    final date = (data['violationDate'] as Timestamp).toDate();
    final formattedDate = DateFormat('EEEE, d MMMM yyyy, HH:mm', 'id_ID').format(date);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text("Detail Pelanggaran: ${data['studentName']}"),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      constraints: const BoxConstraints(maxHeight: 300),
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(border: Border.all(color: Colors.grey), borderRadius: BorderRadius.circular(8)),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Builder(
                          builder: (context) {
                            if (legacyPhoto != null && legacyPhoto.isNotEmpty) {
                              return Image.memory(base64Decode(legacyPhoto), fit: BoxFit.contain);
                            }
                            if (hasPhotoFlag) {
                              return FutureBuilder<DocumentSnapshot>(
                                future: _firestore.collection('violation_photos').doc(doc.id).get(),
                                builder: (context, snapshot) {
                                  if (snapshot.connectionState == ConnectionState.waiting) {
                                    return const Padding(padding: EdgeInsets.all(50.0), child: CircularProgressIndicator());
                                  }
                                  if (snapshot.hasData && snapshot.data!.exists) {
                                    final photoData = snapshot.data!.data() as Map<String, dynamic>?;
                                    final String? splitBase64 = photoData?['photoBase64'];
                                    if (splitBase64 != null && splitBase64.isNotEmpty) {
                                      return Image.memory(base64Decode(splitBase64), fit: BoxFit.contain);
                                    }
                                  }
                                  return const Padding(padding: EdgeInsets.all(20.0), child: Text("Gagal memuat foto.", style: TextStyle(color: Colors.red)));
                                },
                              );
                            }
                            return Container(width: double.infinity, height: 150, color: Colors.grey[200], child: const Center(child: Text("Tidak ada foto bukti", style: TextStyle(color: Colors.grey))));
                          },
                        ),
                      ),
                    ),
                  ),
                  _buildInfoRow(Icons.calendar_today, "Waktu", formattedDate),
                  _buildInfoRow(Icons.person, "Nama Siswa", "${data['studentName']}"),
                  _buildInfoRow(Icons.class_, "Kelas", "${data['className']}"),
                  const Divider(),
                  _buildInfoRow(Icons.rule, "Pelanggaran", "${data['violationDescription']}"),
                  _buildInfoRow(Icons.category, "Kategori", "${data['violationCategory'] ?? '-'}"),
                  _buildInfoRow(Icons.report, "Poin", "${data['violationPoints']} Poin"),
                  const Divider(),
                  _buildInfoRow(Icons.supervisor_account, "Pelapor", "${data['reportingTeacherName']}"),
                ],
              ),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text("Tutup"))],
        );
      },
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.grey[600]),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])), Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500))])),
        ],
      ),
    );
  }

  // --- PRINT OPTIONS ---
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
                      onPressed: () async {
                        bool proceed = await PdfService.showLegalSizeWarning(context);
                        if (!proceed) return;
                        Navigator.of(context).pop();
                        PdfService.generatePdf(dataToPrint: _filteredReports, reportTitle: 'Laporan Sesuai Filter: ${_filterController.text}');
                      },
                    ),
                    const Divider(height: 30),
                    const Text('Cetak Laporan Lengkap per Siswa:'),
                    DropdownButton<String>(
                      value: selectedStudent,
                      isExpanded: true,
                      items: _allStudentNames.map((name) => DropdownMenuItem(value: name, child: Text(name))).toList(),
                      onChanged: (val) { if (val != null) setDialogState(() => selectedStudent = val); },
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        if (selectedStudent != null) {
                          bool proceed = await PdfService.showLegalSizeWarning(context);
                          if (!proceed) return;
                          Navigator.of(context).pop();
                          // Fetch khusus untuk PDF
                          var snapshot = await _firestore.collection('violation_reports').where('studentName', isEqualTo: selectedStudent).orderBy('violationDate', descending: true).get();
                          PdfService.generatePdf(dataToPrint: snapshot.docs, reportTitle: 'Laporan Lengkap Siswa: $selectedStudent');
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
                      onChanged: (val) { if (val != null) setDialogState(() => selectedClass = val); },
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        if (selectedClass != null) {
                          bool proceed = await PdfService.showLegalSizeWarning(context);
                          if (!proceed) return;
                          Navigator.of(context).pop();
                          // Fetch khusus untuk PDF
                          var snapshot = await _firestore.collection('violation_reports').where('className', isEqualTo: selectedClass).orderBy('violationDate', descending: true).get();
                          PdfService.generatePdf(dataToPrint: snapshot.docs, reportTitle: 'Laporan Lengkap Kelas: $selectedClass');
                        }
                      },
                      child: const Text('Cetak Laporan Kelas Ini'),
                    ),
                  ],
                ),
              ),
              actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Batal'))],
            );
          },
        );
      },
    );
  }

  Widget _buildGroupedLayout() {
    if (_groupedReports.isEmpty) return const Center(child: Text('Tidak ada data yang ditemukan.'));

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
              decoration: BoxDecoration(color: totalPoints >= 20 ? colorError : colorPrimary, shape: BoxShape.circle),
              child: Text('$totalPoints', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  showCheckboxColumn: false,
                  headingRowColor: MaterialStateColor.resolveWith((states) => Colors.grey.shade100),
                  columns: const [
                    DataColumn(label: Text('Tanggal', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Pelanggaran', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Poin', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Pelapor', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Foto', style: TextStyle(fontWeight: FontWeight.bold))),
                  ],
                  rows: studentReports.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final date = (data['violationDate'] as Timestamp).toDate();
                    final formattedDate = DateFormat('dd MMM yyyy', 'id_ID').format(date);
                    
                    final hasPhoto = (data['photoBase64'] != null && (data['photoBase64'] as String).isNotEmpty) || (data['hasPhoto'] == true);
                    
                    return DataRow(
                      onSelectChanged: (_) => _showReportDetailDialog(doc),
                      cells: [
                        DataCell(Text(formattedDate)),
                        DataCell(Container(width: 300, child: Text(data['violationDescription'] ?? '', overflow: TextOverflow.visible))),
                        DataCell(Text(data['violationPoints']?.toString() ?? '0')),
                        DataCell(Text(data['reportingTeacherName'] ?? '')),
                        DataCell(hasPhoto ? const Icon(Icons.image, color: colorPrimary) : const Icon(Icons.image_not_supported, color: Colors.grey)),
                      ],
                    );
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

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        children: [
          // CARD FILTER
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                        controller: _filterController,
                        decoration: const InputDecoration(labelText: 'Cari Nama Siswa atau Kelas...', border: OutlineInputBorder(), prefixIcon: Icon(Icons.search)),
                        onChanged: (value) => _applyFilter(), 
                    ),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(onPressed: _applyFilter, style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18), backgroundColor: colorPrimary, foregroundColor: Colors.white), child: const Text('Cari')),
                  const SizedBox(width: 8),
                  OutlinedButton(style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18)), onPressed: _resetFilter, child: const Text('Reset')),
                  const SizedBox(width: 16),
                  ElevatedButton.icon(icon: const Icon(Icons.print), label: const Text('Cetak/Unduh'), onPressed: _filteredReports.isEmpty ? null : _showPrintOptionsDialog, style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18), backgroundColor: Colors.green, foregroundColor: Colors.white)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          // LIST DATA
          // Di sini kita ganti CircularProgressIndicator dengan SizedBox
          // Karena Loader Lottie akan muncul di atas (overlay) dari GlobalLoader
          Expanded(
            child: _isLoading 
                ? const SizedBox.shrink() // Kosongkan area tabel saat loading
                : _buildGroupedLayout()
          ),

          // --- PAGINATION CONTROL ---
          if (!_isLoading && _filteredReports.isNotEmpty)
            CustomPagination(
              totalItems: _filteredReports.length,
              itemsPerPage: _itemsPerPage,
              currentPage: _currentPage,
              onPageChanged: (newPage) {
                setState(() {
                  _currentPage = newPage;
                  _updatePagination();
                });
              },
              onItemsPerPageChanged: (newLimit) {
                setState(() {
                  _itemsPerPage = newLimit;
                  _currentPage = 1; 
                  _updatePagination();
                });
              },
            ),
        ],
      ),
    );
  }
}