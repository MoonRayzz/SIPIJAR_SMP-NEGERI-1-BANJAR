// File: lib/web/admin/manajemen/manajemen_pelanggaran_page.dart
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'edit_laporan_page.dart'; // Import halaman edit yang baru kita buat

class ManajemenPelanggaranPage extends StatefulWidget {
  const ManajemenPelanggaranPage({super.key});

  @override
  State<ManajemenPelanggaranPage> createState() => _ManajemenPelanggaranPageState();
}

class _ManajemenPelanggaranPageState extends State<ManajemenPelanggaranPage> {
  final CollectionReference _reportsCollection = FirebaseFirestore.instance.collection('violation_reports');

  // Filter & Search
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedMonthYear;
  List<DropdownMenuItem<String>> _monthYearOptions = [const DropdownMenuItem(value: null, child: Text("Semua Bulan"))];
  bool _isFetchingMonths = true;
  Timer? _debounce;
  bool _isDeletingMonth = false;

  @override
  void initState() {
    super.initState();
    _fetchDistinctMonths();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  // Logic Fetch Bulan (Sama dengan Mobile)
  Future<void> _fetchDistinctMonths() async {
    if (!_isFetchingMonths) setState(() => _isFetchingMonths = true);
    try {
      QuerySnapshot snapshot = await _reportsCollection.orderBy('violationDate', descending: true).get();
      Set<String> uniqueMonths = {};
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final date = (data['violationDate'] as Timestamp?)?.toDate();
        if (date != null) uniqueMonths.add(DateFormat('yyyy-MM').format(date));
      }

      List<DropdownMenuItem<String>> options = [const DropdownMenuItem(value: null, child: Text("Semua Bulan"))];
      for (String monthYear in uniqueMonths) {
        DateTime date = DateFormat('yyyy-MM').parse(monthYear);
        options.add(DropdownMenuItem(value: monthYear, child: Text(DateFormat('MMMM yyyy', 'id_ID').format(date))));
      }

      if (mounted) setState(() { _monthYearOptions = options; _isFetchingMonths = false; });
    } catch (e) {
      if (mounted) setState(() => _isFetchingMonths = false);
    }
  }

  void _onSearchChanged() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _searchQuery = _searchController.text.toLowerCase());
    });
  }

  // --- LOGIKA HAPUS SINGLE (BATCH WRITE) ---
  Future<void> _deleteReport(String docId) async {
    bool confirm = await showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("Hapus Laporan?"),
      content: const Text("Data akan dihapus permanen dan poin siswa akan dikurangi."),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: colorError, foregroundColor: Colors.white), child: const Text("Hapus")),
      ],
    )) ?? false;

    if (!confirm) return;

    try {
      final docRef = _reportsCollection.doc(docId);
      final docSnap = await docRef.get();
      if (!docSnap.exists) return;

      final data = docSnap.data() as Map<String, dynamic>;
      final int points = (data['violationPoints'] as num?)?.toInt() ?? 0;
      final DocumentReference? studentRef = data['studentRef'] as DocumentReference?;

      final batch = FirebaseFirestore.instance.batch();
      batch.delete(docRef);
      
      if (studentRef != null && points > 0) {
        batch.update(studentRef, {'totalViolationPoints': FieldValue.increment(-points)});
      }

      await batch.commit();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Laporan dihapus & Poin disinkronkan"), backgroundColor: Colors.green));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Gagal: $e"), backgroundColor: colorError));
    }
  }

  // --- LOGIKA HAPUS BULANAN (BATCH WRITE) ---
  Future<void> _deleteByMonth() async {
    if (_selectedMonthYear == null) return;
    
    bool confirm = await showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("Hapus SEMUA Laporan Bulan Ini?"),
      content: const Text("PERINGATAN: Semua laporan di bulan yang dipilih akan dihapus. Poin siswa TIDAK otomatis berkurang (Gunakan 'Hitung Ulang Poin' di menu Siswa)."),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: colorError, foregroundColor: Colors.white), child: const Text("YA, Hapus Semua")),
      ],
    )) ?? false;

    if (!confirm) return;

    setState(() => _isDeletingMonth = true);
    try {
      DateTime start = DateFormat('yyyy-MM').parse(_selectedMonthYear!);
      DateTime end = DateTime(start.year, start.month + 1, 1);

      QuerySnapshot snapshot = await _reportsCollection
          .where('violationDate', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('violationDate', isLessThan: Timestamp.fromDate(end))
          .get();

      WriteBatch batch = FirebaseFirestore.instance.batch();
      int count = 0;
      for (var doc in snapshot.docs) {
        batch.delete(doc.reference);
        count++;
        if (count >= 400) { // Limit batch Firestore
          await batch.commit();
          batch = FirebaseFirestore.instance.batch();
          count = 0;
        }
      }
      if (count > 0) await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("${snapshot.docs.length} laporan berhasil dihapus."), backgroundColor: Colors.green));
        setState(() => _selectedMonthYear = null);
        _fetchDistinctMonths();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: colorError));
    } finally {
      if (mounted) setState(() => _isDeletingMonth = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('Manajemen Data Pelanggaran', style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          // HEADER FILTER
          Card(
            margin: const EdgeInsets.all(16),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(
                children: [
                  // Filter Bulan
                  Expanded(
                    flex: 1,
                    child: DropdownButtonFormField<String>(
                      value: _selectedMonthYear,
                      decoration: const InputDecoration(labelText: 'Filter Bulan', border: OutlineInputBorder()),
                      items: _isFetchingMonths ? [] : _monthYearOptions,
                      onChanged: (val) => setState(() => _selectedMonthYear = val),
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Search
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(
                        labelText: 'Cari Nama Siswa...',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Tombol Hapus Bulan
                  if (_selectedMonthYear != null)
                    _isDeletingMonth 
                      ? const CircularProgressIndicator()
                      : ElevatedButton.icon(
                          onPressed: _deleteByMonth,
                          icon: const Icon(Icons.delete_sweep),
                          label: const Text("Hapus Bulan Ini"),
                          style: ElevatedButton.styleFrom(backgroundColor: colorError, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18)),
                        ),
                ],
              ),
            ),
          ),

          // LIST DATA
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _buildQuery(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text("Tidak ada data pelanggaran."));

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    final doc = snapshot.data!.docs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    
                    final date = (data['violationDate'] as Timestamp).toDate();
                    final formattedDate = DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(date);
                    
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      elevation: 1,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.red[50],
                          child: Text("${data['violationPoints']}", style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                        ),
                        title: Text(data['studentName'] ?? 'Siswa', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text("$formattedDate\n${data['violationDescription']}"),
                        isThreeLine: true,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: colorAccent),
                              tooltip: "Edit",
                              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => EditLaporanPage(reportDoc: doc))),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: colorError),
                              tooltip: "Hapus",
                              onPressed: () => _deleteReport(doc.id),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Stream<QuerySnapshot> _buildQuery() {
    Query query = _reportsCollection.orderBy('violationDate', descending: true);

    if (_selectedMonthYear != null) {
      DateTime start = DateFormat('yyyy-MM').parse(_selectedMonthYear!);
      DateTime end = DateTime(start.year, start.month + 1, 1);
      query = query.where('violationDate', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
                   .where('violationDate', isLessThan: Timestamp.fromDate(end));
    }

    if (_searchQuery.isNotEmpty) {
      // Pastikan index Firestore sudah ada untuk ini
      query = query.where('studentName_lowercase', isGreaterThanOrEqualTo: _searchQuery)
                   .where('studentName_lowercase', isLessThan: '$_searchQuery\uf8ff');
    }

    return query.snapshots();
  }
}