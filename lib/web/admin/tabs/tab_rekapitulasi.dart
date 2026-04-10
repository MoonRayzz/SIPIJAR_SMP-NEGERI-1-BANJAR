// File: lib/web/admin/tabs/tab_rekapitulasi.dart
import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sipijar/web/app_colors.dart';
import 'package:sipijar/web/utils/skeleton_loader.dart';
import '../services/pdf_service.dart';
import '../../utils/custom_pagination.dart'; 

class TabRekapitulasi extends StatefulWidget {
  const TabRekapitulasi({super.key});

  @override
  State<TabRekapitulasi> createState() => _TabRekapitulasiState();
}

class _TabRekapitulasiState extends State<TabRekapitulasi> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<DocumentSnapshot> _allReports = []; 
  List<DocumentSnapshot> _filteredReports = []; 
  Map<String, List<DocumentSnapshot>> _groupedReports = {};

  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  List<String> _allStudentNames = [];
  List<String> _allClassNames = [];
  String? _selectedClassFilter;

  int _currentPage = 1;
  int _itemsPerPage = 10; 

  StreamSubscription? _reportsSub;

  @override
  void initState() {
    super.initState();
    _startRealtimeSync(); 
  }

  @override
  void dispose() {
    _searchController.dispose();
    _reportsSub?.cancel();
    super.dispose();
  }

  void _startRealtimeSync() {
    _reportsSub = _firestore
        .collection('violation_reports')
        .orderBy('violationDate', descending: true)
        .snapshots(includeMetadataChanges: true)
        .listen((snapshot) {
      if (mounted) {
        setState(() {
          _allReports = snapshot.docs;
          _filteredReports = List.from(_allReports); 
          _isLoading = false; 
          _extractDropdownData(); 
          _applyFilter(); 
        });
      }
    });
  }

  void _extractDropdownData() {
    final sNames = _allReports.map((d) => (d.data() as Map<String, dynamic>)['studentName'] as String? ?? '').where((s) => s.isNotEmpty).toSet().toList()..sort();
    final cNames = _allReports.map((d) => (d.data() as Map<String, dynamic>)['className'] as String? ?? '').where((s) => s.isNotEmpty && s != "Semua Kelas").toSet().toList()..sort();
    setState(() { _allStudentNames = sNames; _allClassNames = cNames; });
  }

  void _applyFilter() {
    final keyword = _searchController.text.toLowerCase();
    setState(() {
      _filteredReports = _allReports.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final sName = (data['studentName'] ?? '').toString().toLowerCase();
        final sClass = (data['className'] ?? '').toString();
        
        bool matchSearch = keyword.isEmpty || sName.contains(keyword);
        bool matchClass = _selectedClassFilter == null || _selectedClassFilter == "Semua Kelas" || sClass == _selectedClassFilter;
        return matchSearch && matchClass;
      }).toList();
      
      _updatePagination();
    });
  }

  void _updatePagination() {
    _groupedReports.clear();
    for (var doc in _filteredReports) {
      final name = (doc.data() as Map<String, dynamic>)['studentName'] ?? 'Tanpa Nama';
      if (!_groupedReports.containsKey(name)) _groupedReports[name] = [];
      _groupedReports[name]!.add(doc);
    }

    final List<String> uniqueStudents = _groupedReports.keys.toList();
    
    int maxPages = (uniqueStudents.length / _itemsPerPage).ceil();
    if (_currentPage > maxPages && maxPages > 0) _currentPage = maxPages;
    if (_currentPage < 1) _currentPage = 1;

    final int startIndex = (_currentPage - 1) * _itemsPerPage;
    final int endIndex = (startIndex + _itemsPerPage).clamp(0, uniqueStudents.length);

    List<String> paginatedKeys = startIndex >= uniqueStudents.length ? [] : uniqueStudents.sublist(startIndex, endIndex);
    
    Map<String, List<DocumentSnapshot>> paginatedGroups = {};
    for (var key in paginatedKeys) { paginatedGroups[key] = _groupedReports[key]!; }
    _groupedReports = paginatedGroups;
  }

  void _showLoadingDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => const Center(child: CircularProgressIndicator(color: colorPrimary)),
    );
  }

  // --- FITUR BARU: DIALOG EKSPOR PDF LANJUTAN ---
  void _showPrintOptionsDialog() {
    DateTimeRange? selectedDateRange;
    String? selectedStudent;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.print, color: colorPrimary),
                  SizedBox(width: 10),
                  Text('Ekspor Laporan PDF', style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              content: SizedBox(
                width: 500,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // OPSI 1: CETAK SESUAI FILTER SAAT INI
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: colorSurfaceContainerLow, borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("Cetak Data Saat Ini", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                  Text("Mencetak laporan sesuai filter yang sedang aktif di tabel.", style: TextStyle(fontSize: 11, color: colorOutline)),
                                ],
                              ),
                            ),
                            ElevatedButton(
                              onPressed: () async {
                                bool proceed = await PdfService.showLegalSizeWarning(context);
                                if (!context.mounted) return; 
                                if (!proceed) return;
                                
                                Navigator.pop(context); 
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Mulai menyiapkan PDF...")));
                                await PdfService.generatePdf(dataToPrint: _filteredReports, reportTitle: 'Rekapitulasi Sesuai Filter');
                              },
                              style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white),
                              child: const Text("Cetak"),
                            )
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      // OPSI 2: CETAK BERDASARKAN RENTANG TANGGAL (LOKAL FILTER)
                      const Text("Berdasarkan Rentang Tanggal", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(border: Border.all(color: colorOutlineVariant), borderRadius: BorderRadius.circular(8)),
                              child: Text(
                                selectedDateRange == null 
                                  ? "Pilih tanggal mulai & akhir..." 
                                  : "${DateFormat('dd MMM yyyy').format(selectedDateRange!.start)}  -  ${DateFormat('dd MMM yyyy').format(selectedDateRange!.end)}",
                                style: TextStyle(color: selectedDateRange == null ? colorOutline : colorOnSurface, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton(
                            onPressed: () async {
                              final picked = await showDateRangePicker(
                                context: context,
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now(),
                                builder: (context, child) => Theme(data: ThemeData.light().copyWith(colorScheme: const ColorScheme.light(primary: colorPrimary)), child: child!),
                              );
                              if (picked != null) setDialogState(() => selectedDateRange = picked);
                            },
                            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16), side: const BorderSide(color: colorPrimary)),
                            child: const Icon(Icons.date_range, color: colorPrimary),
                          ),
                        ],
                      ),
                      if (selectedDateRange != null) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              bool proceed = await PdfService.showLegalSizeWarning(context);
                              if (!context.mounted) return; 
                              if (!proceed) return;
                              
                              Navigator.pop(context); 
                              _showLoadingDialog(context); 
                              
                              try {
                                DateTime endDate = DateTime(selectedDateRange!.end.year, selectedDateRange!.end.month, selectedDateRange!.end.day, 23, 59, 59);
                                
                                // MENGGUNAKAN LOKAL FILTER (Sangat Cepat)
                                List<DocumentSnapshot> reportsToPrint = _allReports.where((doc) {
                                  final data = doc.data() as Map<String, dynamic>;
                                  final date = (data['violationDate'] as Timestamp).toDate();
                                  return date.isAfter(selectedDateRange!.start.subtract(const Duration(seconds: 1))) && 
                                         date.isBefore(endDate.add(const Duration(seconds: 1)));
                                }).toList();
                                
                                if (!context.mounted) return; 
                                Navigator.pop(context); // Tutup loader

                                if (reportsToPrint.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Tidak ada data pada rentang tanggal tersebut.")));
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Mulai menyiapkan PDF...")));
                                  await PdfService.generatePdf(dataToPrint: reportsToPrint, reportTitle: 'Periode: ${DateFormat('dd MMM yyyy').format(selectedDateRange!.start)} - ${DateFormat('dd MMM yyyy').format(selectedDateRange!.end)}');
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  Navigator.pop(context); 
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
                                }
                              }
                            },
                            icon: const Icon(Icons.download),
                            label: const Text("Cetak Periode Ini"),
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                          ),
                        )
                      ],
                      const SizedBox(height: 24),

                      // OPSI 3: PENCARIAN SISWA KHUSUS (LOKAL FILTER)
                      const Text("Berdasarkan Siswa (Perorangan)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 8),
                      Autocomplete<String>(
                        optionsBuilder: (TextEditingValue textEditingValue) {
                          if (textEditingValue.text == '') return const Iterable<String>.empty();
                          return _allStudentNames.where((String option) {
                            return option.toLowerCase().contains(textEditingValue.text.toLowerCase());
                          });
                        },
                        onSelected: (String selection) {
                          setDialogState(() => selectedStudent = selection);
                        },
                        fieldViewBuilder: (context, textEditingController, focusNode, onFieldSubmitted) {
                          return TextField(
                            controller: textEditingController,
                            focusNode: focusNode,
                            decoration: InputDecoration(
                              hintText: "Ketik nama siswa...",
                              hintStyle: const TextStyle(color: colorOutline, fontSize: 13),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                              prefixIcon: const Icon(Icons.person_search, color: colorOutline),
                              contentPadding: const EdgeInsets.symmetric(vertical: 14)
                            ),
                          );
                        },
                      ),
                      if (selectedStudent != null) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              bool proceed = await PdfService.showLegalSizeWarning(context);
                              if (!context.mounted) return; 
                              if (!proceed) return;
                              
                              Navigator.pop(context); 
                              _showLoadingDialog(context); 
                              
                              try {
                                // MENGGUNAKAN LOKAL FILTER (Sangat Cepat)
                                List<DocumentSnapshot> reportsToPrint = _allReports.where((doc) {
                                  final data = doc.data() as Map<String, dynamic>;
                                  return data['studentName'] == selectedStudent;
                                }).toList();
                                  
                                if (!context.mounted) return; 
                                Navigator.pop(context); // Tutup loader

                                if (reportsToPrint.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Tidak ada data untuk siswa ini.")));
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Mulai menyiapkan PDF...")));
                                  await PdfService.generatePdf(dataToPrint: reportsToPrint, reportTitle: 'Laporan Khusus Siswa: $selectedStudent');
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  Navigator.pop(context); 
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
                                }
                              }
                            },
                            icon: const Icon(Icons.account_box),
                            label: Text("Cetak Laporan: $selectedStudent", overflow: TextOverflow.ellipsis),
                            style: ElevatedButton.styleFrom(backgroundColor: colorPrimaryContainer, foregroundColor: Colors.white),
                          ),
                        )
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("Tutup Panel")),
              ],
            );
          }
        );
      },
    );
  }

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
          title: Text("Detail Kasus: ${data['studentName']}"),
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
                      decoration: BoxDecoration(border: Border.all(color: colorOutlineVariant), borderRadius: BorderRadius.circular(8)),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Builder(
                          builder: (context) {
                            if (legacyPhoto != null && legacyPhoto.isNotEmpty) return Image.memory(base64Decode(legacyPhoto), fit: BoxFit.contain);
                            if (hasPhotoFlag) {
                              return FutureBuilder<DocumentSnapshot>(
                                future: _firestore.collection('violation_photos').doc(doc.id).get(),
                                builder: (context, snapshot) {
                                  if (snapshot.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(50.0), child: CircularProgressIndicator());
                                  if (snapshot.hasData && snapshot.data!.exists) {
                                    final photoData = snapshot.data!.data();
                                    if (photoData != null && photoData is Map<String, dynamic>) {
                                      final splitBase64 = photoData['photoBase64'];
                                      if (splitBase64 != null && splitBase64.isNotEmpty) return Image.memory(base64Decode(splitBase64), fit: BoxFit.contain);
                                    }
                                  }
                                  return const Padding(padding: EdgeInsets.all(20.0), child: Text("Gagal memuat foto.", style: TextStyle(color: Colors.red)));
                                },
                              );
                            }
                            return Container(width: double.infinity, height: 150, color: colorSurfaceContainerHighest, child: const Center(child: Text("Tidak ada foto bukti", style: TextStyle(color: colorOutline))));
                          },
                        ),
                      ),
                    ),
                  ),
                  _buildInfoRow(Icons.calendar_today, "Waktu", formattedDate),
                  _buildInfoRow(Icons.person, "Nama Siswa", "${data['studentName']}"),
                  _buildInfoRow(Icons.class_, "Kelas", "${data['className']}"),
                  const Divider(color: colorOutlineVariant),
                  _buildInfoRow(Icons.rule, "Pelanggaran", "${data['violationDescription']}"),
                  _buildInfoRow(Icons.category, "Kategori", "${data['violationCategory'] ?? '-'}"),
                  _buildInfoRow(Icons.report, "Poin", "${data['violationPoints']} Poin"),
                  const Divider(color: colorOutlineVariant),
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
          Icon(icon, size: 20, color: colorPrimary),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 12, color: colorOutline)), Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: colorOnSurface))])),
        ],
      ),
    );
  }

  void _showStudentHistoryDialog(String studentName, List<DocumentSnapshot> reports) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.history_edu, color: colorPrimary),
              const SizedBox(width: 10),
              Text("Riwayat Lengkap: $studentName", style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          content: SizedBox(
            width: 800, 
            child: SingleChildScrollView(
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(colorSurfaceContainerLow),
                columns: const [
                  DataColumn(label: Text('Tanggal', style: TextStyle(fontWeight: FontWeight.bold))),
                  DataColumn(label: Text('Pelanggaran', style: TextStyle(fontWeight: FontWeight.bold))),
                  DataColumn(label: Text('Poin', style: TextStyle(fontWeight: FontWeight.bold))),
                  DataColumn(label: Text('Pelapor', style: TextStyle(fontWeight: FontWeight.bold))),
                  DataColumn(label: Text('Foto Detail', style: TextStyle(fontWeight: FontWeight.bold))),
                ],
                rows: reports.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final date = (data['violationDate'] as Timestamp).toDate();
                  final formattedDate = DateFormat('dd MMM yyyy\nHH:mm', 'id_ID').format(date);
                  final hasPhoto = (data['photoBase64'] != null && (data['photoBase64'] as String).isNotEmpty) || (data['hasPhoto'] == true);
                  
                  return DataRow(
                    cells: [
                      DataCell(Text(formattedDate, style: const TextStyle(fontSize: 12))),
                      DataCell(SizedBox(width: 250, child: Text(data['violationDescription'] ?? '', style: const TextStyle(fontSize: 13), maxLines: 2, overflow: TextOverflow.ellipsis))),
                      DataCell(Text(data['violationPoints']?.toString() ?? '0', style: const TextStyle(fontWeight: FontWeight.bold, color: colorError))),
                      DataCell(Text(data['reportingTeacherName'] ?? '', style: const TextStyle(fontSize: 12))),
                      DataCell(
                        ElevatedButton.icon(
                          onPressed: () => _showReportDetailDialog(doc),
                          icon: Icon(hasPhoto ? Icons.image : Icons.info_outline, size: 16),
                          label: const Text("Lihat", style: TextStyle(fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: hasPhoto ? colorPrimary : colorSurfaceContainerHighest,
                            foregroundColor: hasPhoto ? Colors.white : colorOnSurfaceVariant,
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text("Tutup"))],
        );
      }
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32.0, 16.0, 32.0, 32.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // PANEL KONTROL TERPADU
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: colorSurfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 4))],
              border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Catatan Kedisiplinan", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: colorPrimary)),
                    Text("Monitoring Data Siswa", style: TextStyle(color: colorOutline, fontSize: 11, fontWeight: FontWeight.w600)),
                  ],
                ),
                Container(width: 1, height: 30, color: colorOutlineVariant.withValues(alpha: 0.5), margin: const EdgeInsets.symmetric(horizontal: 24)),
                Expanded(
                  flex: 3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: colorSurfaceContainerLow, borderRadius: BorderRadius.circular(8)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedClassFilter,
                        hint: const Text("Semua Kelas", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        isExpanded: true,
                        icon: const Icon(Icons.arrow_drop_down, color: colorOutline),
                        items: ["Semua Kelas", ..._allClassNames].map((name) => DropdownMenuItem(value: name, child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)))).toList(),
                        onChanged: (val) { setState(() => _selectedClassFilter = val); _applyFilter(); },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 4,
                  child: Container(
                    decoration: BoxDecoration(color: colorSurfaceContainerLow, borderRadius: BorderRadius.circular(8)),
                    child: TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(hintText: "Cari nama siswa atau NISN...", hintStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: colorOutline), border: InputBorder.none, prefixIcon: Icon(Icons.search, size: 20, color: colorOutline), contentPadding: EdgeInsets.symmetric(vertical: 14)),
                      onChanged: (_) => _applyFilter(),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: _showPrintOptionsDialog,
                  icon: const Icon(Icons.picture_as_pdf, size: 16),
                  label: const Text("Ekspor Lanjutan", style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // GRID DATA SISWA ATAU SKELETON
          Expanded(
            child: _isLoading 
                ? _buildSkeletonGrid()
                : _groupedReports.isEmpty 
                    ? const Center(child: Text('Tidak ada data yang ditemukan.', style: TextStyle(color: colorOutline, fontSize: 16, fontWeight: FontWeight.w600)))
                    : GridView.builder(
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 450,
                          mainAxisExtent: 310, 
                          crossAxisSpacing: 24,
                          mainAxisSpacing: 24,
                        ),
                        itemCount: _groupedReports.keys.length,
                        itemBuilder: (context, index) {
                          String studentName = _groupedReports.keys.elementAt(index);
                          List<DocumentSnapshot> reports = _groupedReports[studentName]!;
                          
                          int totalPoints = 0;
                          String className = '';
                          for (var doc in reports) {
                            final data = doc.data() as Map<String, dynamic>;
                            totalPoints += (data['violationPoints'] as num?)?.toInt() ?? 0;
                            if (className.isEmpty) className = data['className'] ?? '';
                          }

                          final lastReportData = reports.first.data() as Map<String, dynamic>;
                          final String lastViolation = lastReportData['violationDescription'] ?? 'Pelanggaran';
                          final DateTime lastDate = (lastReportData['violationDate'] as Timestamp).toDate();

                          String status = "Aman";
                          Color statusColor = colorPrimary;
                          Color statusBg = colorSecondaryContainer;
                          if (totalPoints >= 61) { status = "Kritis"; statusColor = colorError; statusBg = colorErrorContainer; }
                          else if (totalPoints >= 21) { status = "Peringatan"; statusColor = colorWarning; statusBg = colorWarningContainer; }

                          return Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 20, offset: const Offset(0, 10))]),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(radius: 24, backgroundColor: statusBg, child: Icon(Icons.person, color: statusColor, size: 28)),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(studentName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: colorOnSurface), overflow: TextOverflow.ellipsis),
                                          Text("Kelas $className", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: colorOutline)),
                                        ],
                                      ),
                                    ),
                                    Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(20)), child: Text(status, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: statusColor)))
                                  ],
                                ),
                                const Spacer(), 
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(color: colorSurfaceContainerLow, borderRadius: BorderRadius.circular(12)),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text("PELANGGARAN TERAKHIR", style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: colorOutline, letterSpacing: 1.5)),
                                      const SizedBox(height: 6),
                                      Text(lastViolation, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colorOnSurface), overflow: TextOverflow.ellipsis, maxLines: 2),
                                      const SizedBox(height: 4),
                                      Text(DateFormat('dd MMMM yyyy').format(lastDate), style: const TextStyle(fontSize: 11, color: colorOnSurfaceVariant)),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text("Total: $totalPoints Pts", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: statusColor)),
                                    ElevatedButton.icon(
                                      onPressed: () => _showStudentHistoryDialog(studentName, reports),
                                      icon: const Icon(Icons.manage_search, size: 16),
                                      label: const Text("Lihat Detail", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                      style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white, elevation: 1, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                                    ),
                                  ],
                                )
                              ],
                            ),
                          );
                        },
                      ),
          ),
          
          if (!_isLoading && _filteredReports.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 24.0),
              child: CustomPagination(
                totalItems: _allStudentNames.length, 
                itemsPerPage: _itemsPerPage,
                currentPage: _currentPage,
                onPageChanged: (newPage) { setState(() { _currentPage = newPage; _updatePagination(); }); },
                onItemsPerPageChanged: (newLimit) { setState(() { _itemsPerPage = newLimit; _currentPage = 1; _updatePagination(); }); },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSkeletonGrid() {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 450,
        mainAxisExtent: 310, 
        crossAxisSpacing: 24,
        mainAxisSpacing: 24,
      ),
      itemCount: 6,
      itemBuilder: (context, index) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16)),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonUI(width: 48, height: 48, borderRadius: BorderRadius.all(Radius.circular(24))),
                  SizedBox(width: 16),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SkeletonUI(width: 150, height: 16), SizedBox(height: 8), SkeletonUI(width: 80, height: 12)])),
                  SkeletonUI(width: 60, height: 24, borderRadius: BorderRadius.all(Radius.circular(12))),
                ],
              ),
              Spacer(),
              SkeletonUI(width: double.infinity, height: 80, borderRadius: BorderRadius.all(Radius.circular(12))),
              SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SkeletonUI(width: 80, height: 20),
                  SkeletonUI(width: 120, height: 40, borderRadius: BorderRadius.all(Radius.circular(8))),
                ],
              )
            ],
          ),
        );
      },
    );
  }
}