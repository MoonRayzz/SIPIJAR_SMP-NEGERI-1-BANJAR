// File: lib/web/admin/manajemen/manajemen_kelas_page.dart
// ignore_for_file: deprecated_member_use, use_build_context_synchronously, no_leading_underscores_for_local_identifiers, unnecessary_to_list_in_spreads, avoid_types_as_parameter_names, curly_braces_in_flow_control_structures

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/web/app_colors.dart'; 
import 'package:sipijar/web/utils/skeleton_loader.dart';

class ManajemenKelasPage extends StatefulWidget {
  const ManajemenKelasPage({super.key});

  @override
  State<ManajemenKelasPage> createState() => _ManajemenKelasPageState();
}

class _ManajemenKelasPageState extends State<ManajemenKelasPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _searchController = TextEditingController();
  
  List<DocumentSnapshot> _allClasses = [];
  Map<String, List<DocumentSnapshot>> _groupedClasses = {}; 
  List<DocumentSnapshot> _allTeachers = [];
  
  // FIX: Map ini sekarang menyimpan jumlah siswa berdasarkan ID DOKUMEN KELAS
  Map<String, int> _studentCounts = {}; 
  
  bool _isLoading = true;
  StreamSubscription? _classSub;
  StreamSubscription? _teacherSub;
  StreamSubscription? _studentSub;

  @override
  void initState() {
    super.initState();
    _listenToData();
  }

  @override
  void dispose() {
    _classSub?.cancel();
    _teacherSub?.cancel();
    _studentSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // --- 1. REALTIME DATA LISTENER ---
  void _listenToData() {
    // A. Listen Master Guru
    _teacherSub = _firestore.collection('teachers').orderBy('name').snapshots().listen((snap) {
      if (mounted) setState(() => _allTeachers = snap.docs);
    });

    // B. FIX LOGIKA HITUNG SISWA: Mengambil data dari koleksi 'students' secara realtime
    _studentSub = _firestore.collection('students').snapshots().listen((snap) {
      if (mounted) {
        Map<String, int> counts = {};
        for (var doc in snap.docs) {
          final data = doc.data();
          // Di kode Anda: field-nya adalah 'currentClassRef' (DocumentReference)
          final DocumentReference? classRef = data['currentClassRef'] as DocumentReference?;
          if (classRef != null) {
            String classId = classRef.id; // Ambil ID Dokumen Kelas
            counts[classId] = (counts[classId] ?? 0) + 1;
          }
        }
        setState(() {
          _studentCounts = counts;
          _processSortingAndGrouping(); // Refresh tampilan
        });
      }
    });

    // C. Listen Data Kelas
    _classSub = _firestore.collection('classes').snapshots().listen((snap) {
      if (mounted) {
        _allClasses = snap.docs;
        _processSortingAndGrouping();
        setState(() => _isLoading = false);
      }
    });
  }

  // --- 2. LOGIKA NATURAL SORT (A1 - A11) & GROUPING (GRADE LEVEL) ---
  void _processSortingAndGrouping() {
    final query = _searchController.text.toLowerCase();

    // Filter Pencarian
    List<DocumentSnapshot> filtered = _allClasses.where((doc) {
      final data = doc.data() as Map<String, dynamic>;
      final className = (data['className'] ?? '').toString().toLowerCase();
      return className.contains(query);
    }).toList();

    // FUNGSI NATURAL SORT: Menangani urutan A1, A2... A11 agar tidak melompat
    int _naturalCompare(String a, String b) {
      return a.replaceAllMapped(RegExp(r'\d+'), (m) => m.group(0)!.padLeft(5, '0'))
              .compareTo(b.replaceAllMapped(RegExp(r'\d+'), (m) => m.group(0)!.padLeft(5, '0')));
    }

    filtered.sort((a, b) => _naturalCompare(a['className'] ?? '', b['className'] ?? ''));

    // GROUPING BERDASARKAN TINGKAT (VII, VIII, IX)
    Map<String, List<DocumentSnapshot>> groups = {};
    for (var doc in filtered) {
      final data = doc.data() as Map<String, dynamic>;
      String grade = data['gradeLevel'] ?? 'Lainnya'; // Menggunakan field gradeLevel dari database
      if (!groups.containsKey(grade)) groups[grade] = [];
      groups[grade]!.add(doc);
    }

    _groupedClasses = groups;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      body: CustomScrollView(
        slivers: [
          _buildAppBar(),
          _buildStatBar(),
          _buildSearchBar(),

          if (_isLoading)
            _buildSkeletonGrid()
          else if (_groupedClasses.isEmpty)
            const SliverFillRemaining(child: Center(child: Text("Data kelas tidak ditemukan.")))
          else
            ..._groupedClasses.entries.map((entry) => _buildGroupSection(entry.key, entry.value)).toList(),
          
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }

  // --- UI WIDGET COMPONENTS ---

  Widget _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 100, floating: true, pinned: true,
      backgroundColor: colorSurfaceContainerLowest, elevation: 0,
      flexibleSpace: const FlexibleSpaceBar(
        titlePadding: EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        centerTitle: false,
        title: Text("Registri Kelas & Wali", style: TextStyle(color: colorOnSurface, fontWeight: FontWeight.w800, fontSize: 20)),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 32, top: 12, bottom: 12),
          child: ElevatedButton.icon(
            onPressed: () => _showFormDialog(),
            icon: const Icon(Icons.add_box_rounded, size: 20),
            label: const Text("Tambah Kelas"),
            style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          ),
        )
      ],
    );
  }

  Widget _buildStatBar() {
    int totalSiswa = _studentCounts.values.fold(0, (sum, count) => sum + count);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 8, 32, 24),
        child: Row(
          children: [
            _buildHeaderStat("Total Kelas", "${_allClasses.length}", Icons.door_front_door, colorPrimary),
            const SizedBox(width: 24),
            _buildHeaderStat("Total Siswa", "$totalSiswa", Icons.groups_rounded, Colors.teal),
            const SizedBox(width: 24),
            _buildHeaderStat("Grup Tingkat", "${_groupedClasses.keys.length}", Icons.layers_rounded, Colors.orange),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16), border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.5))),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() => _processSortingAndGrouping()),
            decoration: const InputDecoration(hintText: "Cari nama kelas...", prefixIcon: Icon(Icons.search_rounded, color: colorOutline), border: InputBorder.none),
          ),
        ),
      ),
    );
  }

  Widget _buildGroupSection(String grade, List<DocumentSnapshot> classes) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(32, 40, 32, 0),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16, left: 8),
              child: Row(
                children: [
                  Text("TINGKAT $grade", style: const TextStyle(fontWeight: FontWeight.w900, color: colorOutline, letterSpacing: 2, fontSize: 12)),
                  const SizedBox(width: 16),
                  const Expanded(child: Divider(color: colorOutlineVariant)),
                ],
              ),
            ),
          ),
          SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 450, mainAxisExtent: 180, crossAxisSpacing: 24, mainAxisSpacing: 24),
            delegate: SliverChildBuilderDelegate(
              (context, index) => _buildClassCard(classes[index]),
              childCount: classes.length,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassCard(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final String className = data['className'] ?? '-';
    
    // RESOLVE WALI KELAS (DARI DocumentReference)
    String teacherName = "Wali belum diset";
    DocumentReference? tr = data['homeroomTeacherRef'] as DocumentReference?; 
    if (tr != null && _allTeachers.isNotEmpty) {
      try {
        final teacherDoc = _allTeachers.firstWhere((t) => t.reference.path == tr.path);
        teacherName = (teacherDoc.data() as Map)['name'] ?? '-';
      } catch (_) {}
    }

    // FIX HITUNG SISWA: Mengambil data dari Map yang menggunakan ID DOKUMEN KELAS
    final int studentCount = _studentCounts[doc.id] ?? 0;

    return Container(
      decoration: BoxDecoration(
        color: colorSurfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.3)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Stack(
        children: [
          Positioned(right: -5, top: -5, child: Icon(Icons.school_rounded, size: 80, color: colorPrimary.withValues(alpha: 0.03))),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(color: colorPrimary, borderRadius: BorderRadius.circular(10)),
                      child: Text(className, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                    ),
                    Row(
                      children: [
                        IconButton(icon: const Icon(Icons.edit_document, color: colorPrimary, size: 22), onPressed: () => _showFormDialog(doc)),
                        IconButton(icon: const Icon(Icons.delete_forever_rounded, color: colorError, size: 22), onPressed: () => _deleteClass(doc)),
                      ],
                    )
                  ],
                ),
                const Spacer(),
                Row(
                  children: [
                    const Icon(Icons.person_pin_rounded, size: 16, color: colorOutline),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        teacherName, 
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: colorOnSurface),
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("STATUS TERDAFTAR", style: TextStyle(fontSize: 10, color: colorOutline, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                    Text("$studentCount SISWA", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: colorPrimary)),
                  ],
                )
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- CRUD FORM DIALOG (Sesuai Logika Reference Anda) ---

  void _showFormDialog([DocumentSnapshot? classDoc]) {
    var classData = classDoc?.data() as Map<String, dynamic>?;

    final classNameController = TextEditingController(text: classData?['className'] ?? '');
    final gradeLevelController = TextEditingController(text: classData?['gradeLevel'] ?? '');
    final phoneController = TextEditingController(text: classData?['homeroomTeacherPhone'] ?? '');

    DocumentReference? currentTeacherRef = classData?['homeroomTeacherRef'] as DocumentReference?;
    DocumentSnapshot? selectedTeacher;

    if (currentTeacherRef != null && _allTeachers.isNotEmpty) {
      try {
        selectedTeacher = _allTeachers.firstWhere((doc) => doc.reference.path == currentTeacherRef.path);
      } catch (_) {}
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(classDoc == null ? 'Tambah Kelas' : 'Edit Informasi Kelas', style: const TextStyle(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: classNameController, decoration: const InputDecoration(labelText: "Nama Kelas", border: OutlineInputBorder())),
                const SizedBox(height: 16),
                TextField(controller: gradeLevelController, decoration: const InputDecoration(labelText: "Tingkat (VII, VIII, IX)", border: OutlineInputBorder())),
                const SizedBox(height: 16),
                DropdownButtonFormField<DocumentSnapshot>(
                  value: selectedTeacher,
                  isExpanded: true,
                  hint: const Text("Pilih Wali Kelas"),
                  items: _allTeachers.map((t) => DropdownMenuItem(value: t, child: Text((t.data() as Map)['name'] ?? '-'))).toList(),
                  onChanged: (val) {
                    setDialogState(() {
                      selectedTeacher = val;
                      phoneController.text = (val?.data() as Map?)?['phone'] ?? '';
                    });
                  },
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                ),
                const SizedBox(height: 16),
                TextField(controller: phoneController, decoration: const InputDecoration(labelText: "No. HP Wali Kelas", border: OutlineInputBorder())),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Batal")),
            ElevatedButton(
              onPressed: () async {
                if (selectedTeacher == null || classNameController.text.isEmpty) return;
                final data = {
                  'className': classNameController.text.trim(),
                  'gradeLevel': gradeLevelController.text.trim(),
                  'homeroomTeacherRef': selectedTeacher!.reference, 
                  'homeroomTeacherPhone': phoneController.text.trim(),
                  'updatedAt': FieldValue.serverTimestamp(),
                };
                if (classDoc == null) await _firestore.collection('classes').add(data);
                else await _firestore.collection('classes').doc(classDoc.id).update(data);
                Navigator.pop(context);
              },
              child: const Text("Simpan"),
            )
          ],
        ),
      ),
    );
  }

  Future<void> _deleteClass(DocumentSnapshot doc) async {
    bool confirm = await showDialog(context: context, builder: (ctx) => AlertDialog(title: const Text("Hapus Kelas?"), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")), ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: colorError, foregroundColor: Colors.white), child: const Text("Hapus"))]));
    if (confirm == true) await _firestore.collection('classes').doc(doc.id).delete();
  }

  Widget _buildHeaderStat(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16), border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.5))),
        child: Row(
          children: [
            Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 24)),
            const SizedBox(width: 16),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: colorOutline)), Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))]),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeletonGrid() {
    return SliverPadding(
      padding: const EdgeInsets.all(32),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 450, mainAxisExtent: 180, crossAxisSpacing: 24, mainAxisSpacing: 24),
        delegate: SliverChildBuilderDelegate((ctx, i) => SkeletonUI(borderRadius: BorderRadius.circular(20)), childCount: 6),
      ),
    );
  }
}