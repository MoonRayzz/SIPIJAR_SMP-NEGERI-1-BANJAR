// File: lib/web/admin/manajemen/manajemen_pelanggaran_page.dart
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sipijar/web/app_colors.dart';
import 'package:sipijar/web/utils/skeleton_loader.dart';
import 'edit_laporan_page.dart';

class ManajemenPelanggaranPage extends StatefulWidget {
  const ManajemenPelanggaranPage({super.key});

  @override
  State<ManajemenPelanggaranPage> createState() => _ManajemenPelanggaranPageState();
}

class _ManajemenPelanggaranPageState extends State<ManajemenPelanggaranPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _searchController = TextEditingController();
  
  List<DocumentSnapshot> _allReports = [];
  List<DocumentSnapshot> _filteredReports = [];
  bool _isLoading = true;
  StreamSubscription? _subscription;

  @override
  void initState() {
    super.initState();
    _listenToReports();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _listenToReports() {
    _subscription = _firestore
        .collection('violation_reports')
        .orderBy('violationDate', descending: true)
        .snapshots(includeMetadataChanges: true)
        .listen((snap) {
      if (mounted) {
        setState(() {
          _allReports = snap.docs;
          _applyFilter();
          _isLoading = false;
        });
      }
    });
  }

  void _applyFilter() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredReports = _allReports.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final name = (data['studentName'] ?? '').toString().toLowerCase();
        final kelas = (data['className'] ?? '').toString().toLowerCase();
        final desc = (data['violationDescription'] ?? '').toString().toLowerCase();
        return name.contains(query) || kelas.contains(query) || desc.contains(query);
      }).toList();
    });
  }

  Future<void> _deleteReport(DocumentSnapshot doc) async {
    bool confirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Hapus Laporan?"),
        content: const Text("Tindakan ini akan mengembalikan poin siswa dan menghapus bukti foto secara permanen."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text("Hapus Permanen"),
          ),
        ],
      )
    ) ?? false;

    if (!confirm) return;

    try {
      final data = doc.data() as Map<String, dynamic>;
      final DocumentReference? studentRef = data['studentRef'] as DocumentReference?;
      final int points = (data['violationPoints'] as num? ?? 0).toInt();

      await _firestore.runTransaction((transaction) async {
        transaction.delete(doc.reference);
        if (studentRef != null) {
          transaction.update(studentRef, {'totalViolationPoints': FieldValue.increment(-points)});
        }
        transaction.delete(_firestore.collection('violation_photos').doc(doc.id));
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Laporan telah dibersihkan.")));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Gagal: $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 120,
            floating: true,
            pinned: true,
            backgroundColor: colorSurfaceContainerLowest,
            elevation: 0,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              centerTitle: false,
              title: const Text("Database Laporan", style: TextStyle(color: colorOnSurface, fontWeight: FontWeight.w800, fontSize: 20)),
            ),
          ),

          // STATISTIK CEPAT
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 8, 32, 32),
              child: Row(
                children: [
                  _buildQuickStat("Total Laporan", "${_allReports.length}", Icons.analytics, colorPrimary),
                  const SizedBox(width: 24),
                  _buildQuickStat("Kasus Hari Ini", _countTodayCases(), Icons.today, Colors.orange),
                  const SizedBox(width: 24),
                  _buildQuickStat("Bukti Foto", _countPhotoCases(), Icons.camera_alt, Colors.teal),
                ],
              ),
            ),
          ),

          // SEARCH BOX
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorSurfaceContainerLowest,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.5)),
                ),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: "Cari berdasarkan nama siswa, kelas, atau deskripsi...",
                    prefixIcon: const Icon(Icons.search, color: colorOutline),
                    filled: true,
                    fillColor: colorSurfaceContainerLow,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    contentPadding: EdgeInsets.zero
                  ),
                  onChanged: (_) => _applyFilter(),
                ),
              ),
            ),
          ),

          // LIST DATA
          SliverPadding(
            padding: const EdgeInsets.all(32),
            sliver: _isLoading 
              ? SliverList(delegate: SliverChildBuilderDelegate((ctx, i) => _buildSkeletonRow(), childCount: 5))
              : _filteredReports.isEmpty
                ? const SliverFillRemaining(child: Center(child: Text("Data tidak ditemukan.")))
                : SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _buildModernReportCard(_filteredReports[index]),
                      childCount: _filteredReports.length,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // --- WIDGET KOMPONEN DENGAN FIX PROTEKSI NULL ---

  String _countTodayCases() {
    final now = DateTime.now();
    return _allReports.where((doc) {
      final data = doc.data() as Map<String, dynamic>;
      final timestamp = data['violationDate'] as Timestamp?;
      if (timestamp == null) return false;
      final date = timestamp.toDate();
      return date.day == now.day && date.month == now.month && date.year == now.year;
    }).length.toString();
  }

  // FIX CRASH DISINI: Menggunakan pengecekan Map.containsKey
  String _countPhotoCases() {
    return _allReports.where((doc) {
      final data = doc.data() as Map<String, dynamic>;
      return data.containsKey('hasPhoto') && data['hasPhoto'] == true;
    }).length.toString();
  }

  Widget _buildQuickStat(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: colorSurfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: colorOutline, fontSize: 12, fontWeight: FontWeight.w600)),
                Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildModernReportCard(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final date = (data['violationDate'] as Timestamp?)?.toDate() ?? DateTime.now();
    final points = (data['violationPoints'] as num? ?? 0).toInt();
    
    // FIX CRASH DISINI JUGA:
    final bool hasPhoto = data.containsKey('hasPhoto') ? data['hasPhoto'] : false;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: colorSurfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.3)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (c) => EditLaporanPage(reportDoc: doc))),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 6, height: 50,
                decoration: BoxDecoration(
                  color: points >= 61 ? colorError : (points >= 21 ? Colors.orange : Colors.green),
                  borderRadius: BorderRadius.circular(10)
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(data['studentName'] ?? '-', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text("Kelas ${data['className'] ?? '-'} • ${DateFormat('dd MMM yyyy, HH:mm').format(date)}", style: const TextStyle(color: colorOutline, fontSize: 12)),
                  ],
                ),
              ),
              Expanded(
                flex: 4,
                child: Text(
                  data['violationDescription'] ?? '-',
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: colorOnSurfaceVariant),
                ),
              ),
              Expanded(
                flex: 2,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (hasPhoto) 
                      const Tooltip(message: "Memiliki Foto Bukti", child: Icon(Icons.image, size: 20, color: colorOutline)),
                    const SizedBox(width: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: points >= 61 ? colorErrorContainer : (points >= 21 ? Colors.orange.shade50 : Colors.green.shade50),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        "$points Pts",
                        style: TextStyle(
                          color: points >= 61 ? colorError : (points >= 21 ? Colors.orange : Colors.green),
                          fontWeight: FontWeight.w900, fontSize: 12
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_note_rounded, color: colorPrimary, size: 26),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => EditLaporanPage(reportDoc: doc))),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_sweep_rounded, color: colorError, size: 26),
                    onPressed: () => _deleteReport(doc),
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSkeletonRow() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SkeletonUI(height: 90, borderRadius: BorderRadius.circular(16)),
    );
  }
}