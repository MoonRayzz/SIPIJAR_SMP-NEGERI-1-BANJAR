// File: lib/frontend/manajemen/manajemen_pelanggaran_page.dart
// VERSI 5.1 (FIX MISSING EDIT BUTTON)
// Perbaikan:
// 1. Menambahkan kembali tombol Edit & Hapus di Detail Dialog.
// 2. Navigasi ke EditReportPage sudah dipasang.
// 3. Logika Hapus Laporan (termasuk hapus foto & update poin siswa).

// ignore_for_file: avoid_print, use_build_context_synchronously, deprecated_member_use

import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'package:sipijar/frontend/crud/manajemen_data_pelanggaran/edit_report_page.dart';


class ManajemenPelanggaranPage extends StatefulWidget {
  const ManajemenPelanggaranPage({super.key});

  @override
  State<ManajemenPelanggaranPage> createState() =>
      _ManajemenPelanggaranPageState();
}

class _ManajemenPelanggaranPageState extends State<ManajemenPelanggaranPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // State Data
  bool _isLoading = true;
  List<DocumentSnapshot> _reports = [];
  
  // State Filter
  String? _selectedMonth;
  String? _selectedYear;
  final List<String> _months = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];
  List<String> _years = [];

  @override
  void initState() {
    super.initState();
    _setupInitialDate();
    _initDataStrategy();
  }

  void _setupInitialDate() {
    final now = DateTime.now();
    _selectedMonth = _months[now.month - 1];
    _selectedYear = now.year.toString();
    _years = List.generate(10, (index) => (2020 + index).toString());
  }

  Future<void> _initDataStrategy() async {
    await _loadFromCache();
    await _fetchReports();
  }

  String _getCacheKey() => 'cache_pelanggaran_${_selectedMonth}_$_selectedYear';

  Future<void> _loadFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? cachedData = prefs.getString(_getCacheKey());
      if (cachedData != null) {
        // Cache hit logic (optional implementation)
      }
    } catch (e) {
      print("Cache error: $e");
    }
  }

  Future<void> _fetchReports() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      int monthIndex = _months.indexOf(_selectedMonth!) + 1;
      int year = int.parse(_selectedYear!);

      DateTime start = DateTime(year, monthIndex, 1);
      DateTime end = DateTime(year, monthIndex + 1, 0, 23, 59, 59);

      QuerySnapshot snapshot = await _firestore
          .collection('violation_reports')
          .where('violationDate', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('violationDate', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .orderBy('violationDate', descending: true)
          .get();

      if (mounted) {
        setState(() {
          _reports = snapshot.docs;
          _isLoading = false;
        });
        _saveToCache(snapshot.docs.length); 
      }
    } catch (e) {
      print("Error fetching reports: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveToCache(int count) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_getCacheKey(), jsonEncode({'count': count, 'timestamp': DateTime.now().toIso8601String()}));
  }

  // --- LOGIKA HAPUS LAPORAN ---
  Future<void> _deleteReport(DocumentSnapshot doc) async {
    // Konfirmasi Hapus
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Hapus Laporan?"),
        content: const Text("Tindakan ini tidak dapat dibatalkan. Poin siswa akan dikembalikan."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Batal")),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("Hapus", style: TextStyle(color: Colors.red))),
        ],
      ),
    ) ?? false;

    if (!confirm) return;

    try {
      // Tutup Dialog Detail dulu
      Navigator.pop(context); 
      setState(() => _isLoading = true);

      final data = doc.data() as Map<String, dynamic>;
      final int points = (data['violationPoints'] as num?)?.toInt() ?? 0;
      final DocumentReference? studentRef = data['studentRef'] as DocumentReference?;

      final WriteBatch batch = _firestore.batch();

      // 1. Hapus Dokumen Utama
      batch.delete(doc.reference);

      // 2. Hapus Foto di Koleksi Terpisah (Jika ada)
      final photoRef = _firestore.collection('violation_photos').doc(doc.id);
      batch.delete(photoRef);

      // 3. Kurangi Poin Siswa (Kembalikan poin)
      if (studentRef != null && points > 0) {
        batch.update(studentRef, {'totalViolationPoints': FieldValue.increment(-points)});
      }

      await batch.commit();
      
      // Refresh Data
      _fetchReports();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Laporan berhasil dihapus"), backgroundColor: Colors.green),
      );

    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal menghapus: $e"), backgroundColor: Colors.red),
      );
    }
  }

  // --- DETAIL DIALOG (DENGAN TOMBOL EDIT) ---
  void _showDetailDialog(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final String? legacyPhoto = data['photoBase64'];
    final bool hasPhotoFlag = data['hasPhoto'] ?? false;
    
    final date = (data['violationDate'] as Timestamp).toDate();
    final formattedDate = DateFormat('EEEE, d MMMM yyyy, HH:mm', 'id_ID').format(date);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text("Detail: ${data['studentName']}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // AREA FOTO
                  Center(
                    child: Container(
                      constraints: const BoxConstraints(maxHeight: 250),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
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
                                    return const Padding(padding: EdgeInsets.all(30.0), child: CircularProgressIndicator());
                                  }
                                  if (snapshot.hasData && snapshot.data!.exists) {
                                    final photoData = snapshot.data!.data() as Map<String, dynamic>?;
                                    final String? splitBase64 = photoData?['photoBase64'];
                                    if (splitBase64 != null && splitBase64.isNotEmpty) {
                                      return Image.memory(base64Decode(splitBase64), fit: BoxFit.contain);
                                    }
                                  }
                                  return const Padding(padding: EdgeInsets.all(20.0), child: Icon(Icons.broken_image, color: Colors.grey));
                                },
                              );
                            }
                            return SizedBox(
                              width: double.infinity, height: 120,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [Icon(Icons.image_not_supported_rounded, color: Colors.grey, size: 40), Text("Tidak ada bukti foto", style: TextStyle(color: Colors.grey))],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  
                  _detailRow(Icons.calendar_today, "Waktu", formattedDate),
                  _detailRow(Icons.class_, "Kelas", "${data['className']}"),
                  const Divider(),
                  _detailRow(Icons.warning_amber_rounded, "Pelanggaran", "${data['violationDescription']}", isBold: true),
                  _detailRow(Icons.category, "Kategori", "${data['violationCategory'] ?? '-'}"),
                  _detailRow(Icons.stars_rounded, "Poin", "${data['violationPoints']} Poin", color: colorError),
                  const Divider(),
                  _detailRow(Icons.account_circle, "Pelapor", "${data['reportingTeacherName']}"),
                ],
              ),
            ),
          ),
          
          // --- TOMBOL AKSI (EDIT & HAPUS ADA DI SINI) ---
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Tutup", style: TextStyle(color: Colors.grey)),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // TOMBOL HAPUS
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: colorError),
                  tooltip: "Hapus Laporan",
                  onPressed: () => _deleteReport(doc),
                ),
                // TOMBOL EDIT
                IconButton(
                  icon: const Icon(Icons.edit, color: colorPrimary),
                  tooltip: "Edit Laporan",
                  onPressed: () async {
                    Navigator.pop(context); // Tutup dialog dulu
                    
                    // Pindah ke Halaman Edit
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => EditReportPage(reportDoc: doc),
                      ),
                    );
                    
                    // Refresh data setelah kembali dari Edit
                    _fetchReports();
                  },
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _detailRow(IconData icon, String label, String value, {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color ?? Colors.grey[600]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                Text(value, style: TextStyle(fontSize: 15, fontWeight: isBold ? FontWeight.bold : FontWeight.normal, color: color ?? Colors.black87)),
              ],
            ),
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
        title: const Text("Data Pelanggaran", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: Column(
        children: [
          // HEADER FILTER
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: colorPrimary, borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(24), bottomRight: Radius.circular(24))),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                    child: DropdownButton<String>(
                      value: _selectedMonth,
                      isExpanded: true,
                      underline: const SizedBox(),
                      items: _months.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                      onChanged: (val) { setState(() => _selectedMonth = val); _fetchReports(); },
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 1,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                    child: DropdownButton<String>(
                      value: _selectedYear,
                      isExpanded: true,
                      underline: const SizedBox(),
                      items: _years.map((y) => DropdownMenuItem(value: y, child: Text(y))).toList(),
                      onChanged: (val) { setState(() => _selectedYear = val); _fetchReports(); },
                    ),
                  ),
                ),
              ],
            ),
          ),

          // LIST DATA
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _reports.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.folder_off_rounded, size: 60, color: Colors.grey[300]),
                            const SizedBox(height: 16),
                            Text("Tidak ada data $_selectedMonth $_selectedYear", style: TextStyle(color: Colors.grey[500])),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _reports.length,
                        itemBuilder: (context, index) {
                          final data = _reports[index].data() as Map<String, dynamic>;
                          final date = (data['violationDate'] as Timestamp).toDate();
                          final bool hasEvidence = (data['photoBase64'] != null && (data['photoBase64'] as String).isNotEmpty) || (data['hasPhoto'] == true);

                          return Card(
                            elevation: 2,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            child: InkWell(
                              onTap: () => _showDetailDialog(_reports[index]),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(color: colorPrimary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                                      child: Column(
                                        children: [
                                          Text(DateFormat('dd').format(date), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: colorPrimary)),
                                          Text(DateFormat('MMM').format(date), style: const TextStyle(fontSize: 10, color: colorPrimary)),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(data['studentName'] ?? 'Tanpa Nama', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                          const SizedBox(height: 4),
                                          Text(data['violationDescription'] ?? '-', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(4)), child: Text(data['className'] ?? '-', style: const TextStyle(fontSize: 10, color: Colors.black54))),
                                              const Spacer(),
                                              Icon(hasEvidence ? Icons.image : Icons.image_not_supported, size: 14, color: hasEvidence ? Colors.green : Colors.grey),
                                              const SizedBox(width: 4),
                                              Text(hasEvidence ? "Ada Bukti" : "No Bukti", style: TextStyle(fontSize: 10, color: hasEvidence ? Colors.green : Colors.grey))
                                            ],
                                          )
                                        ],
                                      ),
                                    ),
                                    Container(
                                      margin: const EdgeInsets.only(left: 12),
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(color: colorError.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                                      child: Text("-${data['violationPoints']}", style: const TextStyle(color: colorError, fontWeight: FontWeight.bold, fontSize: 13)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}