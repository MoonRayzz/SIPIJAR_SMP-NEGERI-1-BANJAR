// File: lib/web/admin/manajemen/manajemen_siswa_page.dart
// ignore_for_file: deprecated_member_use, use_build_context_synchronously, curly_braces_in_flow_control_structures

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/web/app_colors.dart';
import 'package:sipijar/web/utils/skeleton_loader.dart';

class ManajemenSiswaPage extends StatefulWidget {
  const ManajemenSiswaPage({super.key});

  @override
  State<ManajemenSiswaPage> createState() => _ManajemenSiswaPageState();
}

class _ManajemenSiswaPageState extends State<ManajemenSiswaPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<DocumentSnapshot> _students = [];
  List<DocumentSnapshot> _allClasses = [];
  
  // OPTIMASI: Map untuk pencarian nama kelas instan (O(1) complexity)
  Map<String, String> _classMap = {};

  int _totalSiswaGlobal = 0;
  int _totalLakiGlobal = 0;
  int _totalPerempuanGlobal = 0;

  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  DocumentSnapshot? _lastDocument;
  final int _limit = 20;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _nisnController = TextEditingController();
  String _selectedGender = 'Laki-laki'; 
  DocumentSnapshot? _selectedClass;

  @override
  void initState() {
    super.initState();
    _fetchInitialData();
    // Listener untuk Infinite Scroll yang lebih responsif di Web
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 300) {
        if (!_isLoadingMore && _hasMore) _fetchStudents();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _nameController.dispose();
    _nisnController.dispose();
    super.dispose();
  }

  // --- DATABASE LOGIC ---

  Future<void> _fetchInitialData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    await Future.wait([
      _fetchClasses(),
      _fetchGlobalStats(),
      _fetchStudents(isSearch: true),
    ]);
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _fetchGlobalStats() async {
    try {
      final collection = _firestore.collection('students');
      // Jalankan 3 query hitung secara paralel (Sangat Cepat)
      final results = await Future.wait([
        collection.count().get(),
        collection.where('gender', isEqualTo: 'Laki-laki').count().get(),
        collection.where('gender', isEqualTo: 'Perempuan').count().get(),
      ]);

      if (mounted) {
        setState(() {
          _totalSiswaGlobal = results[0].count ?? 0;
          _totalLakiGlobal = results[1].count ?? 0;
          _totalPerempuanGlobal = results[2].count ?? 0;
        });
      }
    } catch (e) {
      debugPrint("Gagal ambil statistik: $e");
    }
  }

  Future<void> _fetchClasses() async {
    try {
      var snap = await _firestore.collection('classes').orderBy('className').get(const GetOptions(source: Source.serverAndCache));
      if (mounted) {
        _allClasses = snap.docs;
        // Bangun cache Map untuk lookup kelas
        _classMap = {for (var doc in snap.docs) doc.reference.path: doc.get('className') ?? '-'};
        setState(() {});
      }
    } catch (_) {}
  }

  Future<void> _fetchStudents({bool isSearch = false}) async {
    if (_isLoadingMore) return;
    if (isSearch) {
      _students = [];
      _lastDocument = null;
      _hasMore = true;
    } else {
      setState(() => _isLoadingMore = true);
    }

    try {
      Query query = _firestore.collection('students').orderBy('studentName').limit(_limit);

      if (_searchController.text.isNotEmpty) {
        final search = _searchController.text.toLowerCase();
        query = query.where('studentName_lowercase', isGreaterThanOrEqualTo: search)
                     .where('studentName_lowercase', isLessThanOrEqualTo: '$search\uf8ff');
      }

      if (_lastDocument != null && !isSearch) {
        query = query.startAfterDocument(_lastDocument!);
      }

      var snap = await query.get();
      if (snap.docs.length < _limit) _hasMore = false;
      if (snap.docs.isNotEmpty) _lastDocument = snap.docs.last;

      if (mounted) {
        setState(() {
          _students.addAll(snap.docs);
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  // --- UI WIDGETS ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          _buildAppBar(),
          _buildStatCards(),
          _buildSearchArea(),
          _buildStudentList(),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 120, floating: true, pinned: true,
      backgroundColor: colorSurfaceContainerLowest, elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        centerTitle: false,
        title: const Text("Database Siswa Aktif", style: TextStyle(color: colorOnSurface, fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 32, top: 12, bottom: 12),
          child: ElevatedButton.icon(
            onPressed: () => _showFormDialog(),
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
            label: const Text("Registrasi Siswa"),
            style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          ),
        )
      ],
    );
  }

  Widget _buildStatCards() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 8, 32, 24),
        child: Row(
          children: [
            _buildStatItem("Total Terdaftar", "$_totalSiswaGlobal", Icons.groups_rounded, colorPrimary),
            const SizedBox(width: 24),
            _buildStatItem("Laki-laki", "$_totalLakiGlobal", Icons.male_rounded, Colors.blue),
            const SizedBox(width: 24),
            _buildStatItem("Perempuan", "$_totalPerempuanGlobal", Icons.female_rounded, Colors.pink),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchArea() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16), border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.5))),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onSubmitted: (_) => _fetchStudents(isSearch: true),
                  decoration: const InputDecoration(hintText: "Cari nama lengkap atau NISN...", prefixIcon: Icon(Icons.search_rounded, color: colorOutline), border: InputBorder.none),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: () => _fetchStudents(isSearch: true),
                style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16)),
                child: const Text("Cari"),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStudentList() {
    if (_isLoading) {
      return SliverPadding(
        padding: const EdgeInsets.all(32),
        sliver: SliverList(delegate: SliverChildBuilderDelegate((ctx, i) => _buildSkeletonRow(), childCount: 5)),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.all(32),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            if (index == _students.length) {
               return _hasMore 
                  ? const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
                  : const Center(child: Padding(padding: EdgeInsets.all(16), child: Text("Semua data telah dimuat", style: TextStyle(color: colorOutline, fontSize: 12))));
            }
            return _buildStudentCard(_students[index]);
          },
          childCount: _students.length + 1,
        ),
      ),
    );
  }

  Widget _buildStudentCard(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final bool isMale = (data['gender']?.toString().toLowerCase().startsWith('l') ?? true);
    final int points = (data['totalViolationPoints'] as num? ?? 0).toInt();

    // OPTIMASI: Ambil dari classMap (Instan, tidak ada lag)
    final DocumentReference? ref = data['currentClassRef'] as DocumentReference?;
    final String className = _classMap[ref?.path] ?? "Tidak Terdaftar";

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16), border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.3))),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: (isMale ? Colors.blue : Colors.pink).withValues(alpha: 0.1),
              child: Icon(isMale ? Icons.face_rounded : Icons.face_3_rounded, color: isMale ? Colors.blue : Colors.pink, size: 30),
            ),
            const SizedBox(width: 20),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(data['studentName'] ?? '-', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text("NISN: ${data['nisn'] ?? '-'} • $className", style: const TextStyle(color: colorOutline, fontSize: 13)),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  Text("$points", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: points >= 61 ? colorError : (points >= 21 ? Colors.orange : Colors.green))),
                  const Text("POIN DISIPLIN", style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: colorOutline)),
                ],
              ),
            ),
            Row(
              children: [
                IconButton(icon: const Icon(Icons.edit_note_rounded, color: colorPrimary, size: 26), onPressed: () => _showFormDialog(doc)),
                IconButton(icon: const Icon(Icons.delete_sweep_rounded, color: colorError, size: 26), onPressed: () => _deleteStudent(doc.id)),
              ],
            )
          ],
        ),
      ),
    );
  }

  void _showFormDialog([DocumentSnapshot? studentDoc]) {
    String? docId;
    _selectedClass = null;

    if (studentDoc != null) {
      docId = studentDoc.id;
      final data = studentDoc.data() as Map<String, dynamic>;
      _nameController.text = data['studentName'];
      _nisnController.text = data['nisn'] ?? '';
      String currentG = data['gender']?.toString() ?? 'Laki-laki';
      _selectedGender = currentG.startsWith('L') ? 'Laki-laki' : 'Perempuan';

      DocumentReference? classRef = data['currentClassRef'] as DocumentReference?;
      if (classRef != null && _allClasses.isNotEmpty) {
        try { _selectedClass = _allClasses.firstWhere((doc) => doc.reference.path == classRef.path); } catch (_) {}
      }
    } else {
      _nameController.clear(); _nisnController.clear(); _selectedGender = 'Laki-laki';
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(studentDoc == null ? 'Registrasi Siswa' : 'Edit Siswa'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: _nameController, decoration: const InputDecoration(labelText: 'Nama Lengkap', border: OutlineInputBorder())),
                const SizedBox(height: 16),
                TextField(controller: _nisnController, decoration: const InputDecoration(labelText: 'NISN', border: OutlineInputBorder())),
                const SizedBox(height: 16),
                DropdownButtonFormField<DocumentSnapshot>(
                  value: _selectedClass, isExpanded: true, hint: const Text('Pilih Kelas'),
                  items: _allClasses.map((doc) => DropdownMenuItem(value: doc, child: Text((doc.data() as Map)['className'] ?? '-'))).toList(),
                  onChanged: (val) => setDialogState(() => _selectedClass = val),
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedGender,
                  items: ['Laki-laki', 'Perempuan'].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                  onChanged: (val) => setDialogState(() => _selectedGender = val!),
                  decoration: const InputDecoration(labelText: "Jenis Kelamin", border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Batal")),
            ElevatedButton(
              onPressed: () async {
                if (_nameController.text.isEmpty || _selectedClass == null) return;
                final data = {
                  'studentName': _nameController.text.trim(),
                  'nisn': _nisnController.text.trim(),
                  'gender': _selectedGender,
                  'currentClassRef': _selectedClass!.reference,
                  'studentName_lowercase': _nameController.text.trim().toLowerCase(),
                  'totalViolationPoints': (studentDoc?.data() as Map?)?['totalViolationPoints'] ?? 0,
                };
                if (docId == null) await _firestore.collection('students').add(data);
                else await _firestore.collection('students').doc(docId).update(data);
                await _fetchGlobalStats();
                Navigator.pop(context);
                _fetchStudents(isSearch: true);
              },
              child: const Text("Simpan"),
            )
          ],
        ),
      ),
    );
  }

  Future<void> _deleteStudent(String docId) async {
    bool confirm = await showDialog(context: context, builder: (ctx) => AlertDialog(title: const Text("Hapus Siswa?"), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")), ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: colorError, foregroundColor: Colors.white), child: const Text("Hapus"))]));
    if (confirm) {
      await _firestore.collection('students').doc(docId).delete();
      await _fetchGlobalStats();
      _fetchStudents(isSearch: true);
    }
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16), border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.5))),
        child: Row(
          children: [
            Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color)),
            const SizedBox(width: 16),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: colorOutline, fontSize: 11, fontWeight: FontWeight.bold)), Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))]),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeletonRow() {
    return Padding(padding: const EdgeInsets.only(bottom: 16), child: SkeletonUI(height: 85, borderRadius: BorderRadius.circular(16)));
  }
}