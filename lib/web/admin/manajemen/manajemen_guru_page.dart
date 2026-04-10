// File: lib/web/admin/manajemen/manajemen_guru_page.dart
// ignore_for_file: deprecated_member_use, use_build_context_synchronously, curly_braces_in_flow_control_structures

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/web/app_colors.dart';
import 'package:sipijar/web/utils/skeleton_loader.dart';

class ManajemenGuruPage extends StatefulWidget {
  const ManajemenGuruPage({super.key});

  @override
  State<ManajemenGuruPage> createState() => _ManajemenGuruPageState();
}

class _ManajemenGuruPageState extends State<ManajemenGuruPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _searchController = TextEditingController();
  
  // Controllers untuk Form
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _nipController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  List<DocumentSnapshot> _allTeachers = [];
  List<DocumentSnapshot> _filteredTeachers = [];
  bool _isLoading = true;
  StreamSubscription? _teacherSub;

  @override
  void initState() {
    super.initState();
    _listenToTeachers();
  }

  @override
  void dispose() {
    _teacherSub?.cancel();
    _searchController.dispose();
    _nameController.dispose();
    _nipController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  // --- 1. DATABASE LISTENER (REALTIME) ---
  void _listenToTeachers() {
    _teacherSub = _firestore.collection('teachers').orderBy('name').snapshots().listen((snap) {
      if (mounted) {
        setState(() {
          _allTeachers = snap.docs;
          _applyFilter();
          _isLoading = false;
        });
      }
    });
  }

  void _applyFilter() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredTeachers = _allTeachers.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final name = (data['name'] ?? '').toString().toLowerCase();
        final nip = (data['nip_nipppk'] ?? '').toString().toLowerCase();
        return name.contains(query) || nip.contains(query);
      }).toList();
    });
  }

  // --- 2. UI WIDGETS ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      body: CustomScrollView(
        slivers: [
          _buildAppBar(),
          _buildStatCards(),
          _buildSearchArea(),
          _buildTeacherList(),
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
        title: const Text("Direktori Tenaga Pendidik", 
          style: TextStyle(color: colorOnSurface, fontWeight: FontWeight.w800, fontSize: 20)),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 32, top: 12, bottom: 12),
          child: ElevatedButton.icon(
            onPressed: () => _showFormDialog(),
            icon: const Icon(Icons.person_add_rounded, size: 20),
            label: const Text("Registrasi Guru"),
            style: ElevatedButton.styleFrom(
              backgroundColor: colorPrimary, foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        )
      ],
    );
  }

  Widget _buildStatCards() {
    int countNIP = _allTeachers.where((t) => (t['nip_nipppk'] ?? '').toString().isNotEmpty).length;

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 8, 32, 24),
        child: Row(
          children: [
            _buildStatItem("Total Pendidik", "${_allTeachers.length}", Icons.supervised_user_circle_rounded, colorPrimary),
            const SizedBox(width: 24),
            _buildStatItem("Tersertifikasi NIP", "$countNIP", Icons.verified_user_rounded, Colors.teal),
            const SizedBox(width: 24),
            _buildStatItem("Belum Ada HP", "${_allTeachers.where((t) => (t['phone'] ?? '').isEmpty).length}", Icons.phone_disabled_rounded, colorError),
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
          decoration: BoxDecoration(
            color: colorSurfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.5)),
          ),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => _applyFilter(),
            decoration: const InputDecoration(
              hintText: "Cari berdasarkan nama atau NIP/NIPPPK guru...",
              prefixIcon: Icon(Icons.search_rounded, color: colorOutline),
              border: InputBorder.none,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTeacherList() {
    if (_isLoading) {
      return SliverPadding(
        padding: const EdgeInsets.all(32),
        sliver: SliverList(delegate: SliverChildBuilderDelegate((ctx, i) => _buildSkeletonRow(), childCount: 5)),
      );
    }

    if (_filteredTeachers.isEmpty) {
      return const SliverFillRemaining(child: Center(child: Text("Data guru tidak ditemukan.")));
    }

    return SliverPadding(
      padding: const EdgeInsets.all(32),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => _buildTeacherCard(_filteredTeachers[index]),
          childCount: _filteredTeachers.length,
        ),
      ),
    );
  }

  Widget _buildTeacherCard(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final String name = data['name'] ?? 'Tanpa Nama';
    final String initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: colorSurfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.3)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.01), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: colorPrimary.withValues(alpha: 0.1),
              child: Text(initial, style: const TextStyle(fontWeight: FontWeight.w900, color: colorPrimary, fontSize: 20)),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: colorOnSurface)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.fingerprint_rounded, size: 14, color: colorOutline),
                      const SizedBox(width: 4),
                      Text("NIP: ${data['nip_nipppk'] ?? '-'}", style: const TextStyle(color: colorOutline, fontSize: 13)),
                      const SizedBox(width: 16),
                      const Icon(Icons.phone_iphone_rounded, size: 14, color: colorOutline),
                      const SizedBox(width: 4),
                      Text(data['phone'] ?? '-', style: const TextStyle(color: colorOutline, fontSize: 13)),
                    ],
                  ),
                ],
              ),
            ),
            Row(
              children: [
                IconButton(icon: const Icon(Icons.edit_note_rounded, color: colorPrimary, size: 26), 
                  onPressed: () => _showFormDialog(doc), tooltip: "Edit Guru"),
                IconButton(icon: const Icon(Icons.delete_sweep_rounded, color: colorError, size: 26), 
                  onPressed: () => _deleteTeacher(doc.id, name), tooltip: "Hapus Guru"),
              ],
            )
          ],
        ),
      ),
    );
  }

  // --- 3. CRUD LOGIC (MAINTAINED) ---

  void _showFormDialog([DocumentSnapshot? doc]) {
    if (doc != null) {
      final data = doc.data() as Map<String, dynamic>;
      _nameController.text = data['name'] ?? '';
      _nipController.text = data['nip_nipppk'] ?? '';
      _phoneController.text = data['phone'] ?? '';
    } else {
      _nameController.clear(); _nipController.clear(); _phoneController.clear();
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(doc == null ? "Registrasi Guru Baru" : "Edit Profil Guru", 
          style: const TextStyle(fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildField(_nameController, "Nama Lengkap *", Icons.person_outline),
              const SizedBox(height: 16),
              _buildField(_nipController, "NIP/NIPPPK *", Icons.fingerprint),
              const SizedBox(height: 16),
              _buildField(_phoneController, "Nomor WhatsApp", Icons.phone_android, isPhone: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Batal")),
          ElevatedButton(
            onPressed: () async {
              if (_nameController.text.isEmpty || _nipController.text.isEmpty) return;
              final data = {
                "name": _nameController.text.trim(),
                "nip_nipppk": _nipController.text.trim(),
                "phone": _phoneController.text.trim()
              };
              if (doc == null) await _firestore.collection('teachers').add(data);
              else await _firestore.collection('teachers').doc(doc.id).update(data);
              Navigator.pop(context);
            },
            child: const Text("Simpan Perubahan"),
          )
        ],
      ),
    );
  }

  Future<void> _deleteTeacher(String id, String name) async {
    bool confirm = await showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("Hapus Data Guru?"),
      content: Text("Yakin ingin menghapus $name? Tindakan ini tidak dapat dibatalkan."),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), 
          style: ElevatedButton.styleFrom(backgroundColor: colorError, foregroundColor: Colors.white), 
          child: const Text("Ya, Hapus")),
      ],
    )) ?? false;
    if (confirm) await _firestore.collection('teachers').doc(id).delete();
  }

  // --- HELPERS ---

  Widget _buildField(TextEditingController controller, String label, IconData icon, {bool isPhone = false}) {
    return TextField(
      controller: controller,
      keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
      decoration: InputDecoration(
        labelText: label, prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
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
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(color: colorOutline, fontSize: 11, fontWeight: FontWeight.bold)),
              Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeletonRow() {
    return Padding(padding: const EdgeInsets.only(bottom: 16), child: SkeletonUI(height: 85, borderRadius: BorderRadius.circular(16)));
  }
}