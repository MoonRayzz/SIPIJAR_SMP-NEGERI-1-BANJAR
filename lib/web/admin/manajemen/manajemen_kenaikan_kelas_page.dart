// File: lib/web/admin/manajemen/manajemen_kenaikan_kelas_page.dart
// ignore_for_file: deprecated_member_use, use_build_context_synchronously, curly_braces_in_flow_control_structures

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/web/app_colors.dart';
import 'package:sipijar/web/utils/skeleton_loader.dart';

class ManajemenKenaikanKelasPage extends StatefulWidget {
  const ManajemenKenaikanKelasPage({super.key});

  @override
  State<ManajemenKenaikanKelasPage> createState() => _ManajemenKenaikanKelasPageState();
}

class _ManajemenKenaikanKelasPageState extends State<ManajemenKenaikanKelasPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<DocumentSnapshot> _allClasses = [];
  bool _isLoadingClasses = true;

  DocumentSnapshot? _selectedSourceClass;
  DocumentSnapshot? _selectedDestinationClass;
  bool _isGraduationMode = false;

  List<DocumentSnapshot> _studentsInSourceClass = [];
  bool _isLoadingStudents = false;

  final Map<String, DocumentReference> _selectedStudents = {};
  bool _selectAll = false;
  bool _isPromoting = false;

  @override
  void initState() {
    super.initState();
    _fetchClasses();
  }

  Future<void> _fetchClasses() async {
    try {
      var snap = await _firestore.collection('classes').orderBy('className').get();
      if (mounted) {
        List<DocumentSnapshot> docs = snap.docs;
        docs.sort((a, b) => a['className'].toString().replaceAllMapped(RegExp(r'\d+'), (m) => m.group(0)!.padLeft(5, '0'))
            .compareTo(b['className'].toString().replaceAllMapped(RegExp(r'\d+'), (m) => m.group(0)!.padLeft(5, '0'))));
        setState(() { _allClasses = docs; _isLoadingClasses = false; });
      }
    } catch (_) {}
  }

  Future<void> _fetchStudentsInSourceClass() async {
    if (_selectedSourceClass == null) return;
    setState(() { 
      _isLoadingStudents = true; 
      _studentsInSourceClass = []; 
      _selectedStudents.clear(); 
      _selectAll = false; 
    });

    try {
      var snap = await _firestore.collection('students')
          .where('currentClassRef', isEqualTo: _selectedSourceClass!.reference)
          .orderBy('studentName').get();
      if (mounted) setState(() { _studentsInSourceClass = snap.docs; _isLoadingStudents = false; });
    } catch (_) {
      if (mounted) setState(() => _isLoadingStudents = false);
    }
  }

  void _toggleSelectAll(bool? value) {
    if (value == null) return;
    setState(() {
      _selectAll = value;
      _selectedStudents.clear();
      if (_selectAll) {
        for (var s in _studentsInSourceClass) {
          _selectedStudents[s.id] = s.reference;
        }
      }
    });
  }

  Future<void> _promoteSelectedStudents() async {
    if (!_isGraduationMode && _selectedDestinationClass == null) {
      _showSnack("Pilih kelas tujuan atau aktifkan Mode Kelulusan.");
      return;
    }

    String destinationName = _isGraduationMode ? "ALUMNI / LULUS" : (_selectedDestinationClass!.data() as Map)['className'];

    bool confirm = await showDialog(context: context, builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(_isGraduationMode ? "Konfirmasi Kelulusan" : "Konfirmasi Mutasi"),
      content: Text("Anda akan memproses ${_selectedStudents.length} siswa ke $destinationName. Tindakan ini akan memperbarui data siswa secara massal."),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, true), 
          style: ElevatedButton.styleFrom(backgroundColor: _isGraduationMode ? Colors.red : colorPrimary, foregroundColor: Colors.white), 
          child: const Text("Ya, Proses Data")),
      ],
    )) ?? false;

    if (!confirm) return;

    setState(() => _isPromoting = true);
    try {
      WriteBatch batch = _firestore.batch();
      int count = 0;

      for (var ref in _selectedStudents.values) {
        if (_isGraduationMode) {
          batch.update(ref, {
            'currentClassRef': null,
            'className': 'ALUMNI',
            'isAlumni': true,
            'totalViolationPoints': 0, 
          });
        } else {
          batch.update(ref, {
            'currentClassRef': _selectedDestinationClass!.reference,
            'className': destinationName,
          });
        }
        count++;
        if (count >= 400) { await batch.commit(); batch = _firestore.batch(); count = 0; }
      }
      if (count > 0) await batch.commit();

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Berhasil memproses ${_selectedStudents.length} siswa.")));
      setState(() { 
        _studentsInSourceClass = []; 
        _selectedStudents.clear(); 
        _selectedSourceClass = null; 
        _selectedDestinationClass = null;
        _isGraduationMode = false;
      });
    } catch (e) {
      _showSnack("Gagal: $e");
    } finally {
      if (mounted) setState(() => _isPromoting = false);
    }
  }

  void _showSnack(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text("Pusat Mutasi & Kenaikan Kelas", style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        backgroundColor: colorSurfaceContainerLowest,
        foregroundColor: colorOnSurface,
        elevation: 0,
      ),
      body: _isLoadingClasses ? const Center(child: CircularProgressIndicator()) : CustomScrollView(
        slivers: [
          // 1. PANEL INSTRUKSI (PANDUAN ADMIN)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 24, 32, 0),
              child: _buildInstructionPanel(),
            ),
          ),

          // 2. PANEL KONTROL MUTASI
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: _buildControlPanel(),
            ),
          ),

          // 3. HEADER SELEKSI
          if (_studentsInSourceClass.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: _buildSelectionHeader(),
              ),
            ),

          // 4. DAFTAR SISWA (GRID)
          SliverPadding(
            padding: const EdgeInsets.all(32),
            sliver: _isLoadingStudents 
              ? SliverList(delegate: SliverChildBuilderDelegate((ctx, i) => SkeletonUI(height: 70), childCount: 5))
              : _studentsInSourceClass.isEmpty
                ? const SliverFillRemaining(child: Center(child: Text("Silakan pilih Kelas Asal terlebih dahulu.")))
                : SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 350, mainAxisExtent: 80, crossAxisSpacing: 16, mainAxisSpacing: 16),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _buildStudentItem(_studentsInSourceClass[index]),
                      childCount: _studentsInSourceClass.length,
                    ),
                  ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 120)),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _selectedStudents.isEmpty ? null : _buildExecutionButton(),
    );
  }

  // --- WIDGET PANDUAN PENGGUNAAN ---
  Widget _buildInstructionPanel() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.info_outline_rounded, color: Colors.blue, size: 20),
              SizedBox(width: 12),
              Text("PANDUAN KENAIKAN KELAS TAHUN AJARAN BARU", 
                style: TextStyle(fontWeight: FontWeight.w900, color: Colors.blue, fontSize: 13, letterSpacing: 0.5)),
            ],
          ),
          const SizedBox(height: 16),
          _buildStep(1, "Luluskan Kelas 9 terlebih dahulu (Gunakan Mode Kelulusan)."),
          _buildStep(2, "Setelah Kelas 9 kosong, pindahkan Kelas 8 ke Kelas 9."),
          _buildStep(3, "Setelah Kelas 8 kosong, pindahkan Kelas 7 ke Kelas 8."),
          const SizedBox(height: 8),
          const Text("* Strategi ini mencegah data siswa menumpuk di satu kelas.", 
            style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: colorOutline)),
        ],
      ),
    );
  }

  Widget _buildStep(int num, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("$num.", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.blue)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12, color: colorOnSurface))),
        ],
      ),
    );
  }

  Widget _buildControlPanel() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colorSurfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.5)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 20)],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildClassDropdown(
                  label: "DARI KELAS (ASAL)",
                  color: Colors.orange,
                  value: _selectedSourceClass,
                  onChanged: (val) {
                    setState(() => _selectedSourceClass = val);
                    _fetchStudentsInSourceClass();
                  },
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Icon(Icons.double_arrow_rounded, size: 32, color: colorOutline),
              ),
              Expanded(
                child: _isGraduationMode 
                  ? _buildGraduationPlaceholder()
                  : _buildClassDropdown(
                    label: "KE KELAS (TUJUAN)",
                    color: Colors.green,
                    value: _selectedDestinationClass,
                    enabled: _selectedSourceClass != null,
                    onChanged: (val) => setState(() => _selectedDestinationClass = val),
                  ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Divider(),
          SwitchListTile(
            title: const Text("Aktifkan Mode Kelulusan (Untuk Kelas 9)", style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text("Siswa akan dipindahkan ke status Alumni dan Poin Pelanggaran di-reset."),
            secondary: Icon(Icons.school, color: _isGraduationMode ? Colors.red : colorOutline),
            value: _isGraduationMode,
            activeColor: Colors.red,
            onChanged: (val) => setState(() {
              _isGraduationMode = val;
              if (val) _selectedDestinationClass = null;
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildGraduationPlaceholder() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.red.withValues(alpha: 0.2))),
      child: const Center(child: Text("SET SEBAGAI ALUMNI", style: TextStyle(color: Colors.red, fontWeight: FontWeight.w900, letterSpacing: 1))),
    );
  }

  Widget _buildClassDropdown({required String label, required Color color, required DocumentSnapshot? value, required Function(DocumentSnapshot?) onChanged, bool enabled = true}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: color, letterSpacing: 1.5)),
        const SizedBox(height: 12),
        DropdownButtonFormField<DocumentSnapshot>(
          value: value,
          isExpanded: true,
          decoration: InputDecoration(filled: true, fillColor: colorSurfaceContainerLow.withValues(alpha: 0.5), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
          hint: const Text("Pilih Kelas"),
          items: _allClasses.map((doc) => DropdownMenuItem(value: doc, enabled: doc != _selectedSourceClass, child: Text((doc.data() as Map)['className'], style: const TextStyle(fontWeight: FontWeight.bold)))).toList(),
          onChanged: enabled ? onChanged : null,
        ),
      ],
    );
  }

  Widget _buildSelectionHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(color: colorSurfaceContainerLow, borderRadius: BorderRadius.circular(12)),
      child: CheckboxListTile(
        title: Text("Pilih Semua (${_studentsInSourceClass.length})", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text("${_selectedStudents.length} siswa terpilih"),
        value: _selectAll,
        onChanged: _toggleSelectAll,
        controlAffinity: ListTileControlAffinity.leading,
      ),
    );
  }

  Widget _buildStudentItem(DocumentSnapshot doc) {
    final data = doc.data() as Map;
    final bool isSelected = _selectedStudents.containsKey(doc.id);
    return InkWell(
      onTap: () {
        setState(() {
          if (isSelected) _selectedStudents.remove(doc.id);
          else _selectedStudents[doc.id] = doc.reference;
          _selectAll = _selectedStudents.length == _studentsInSourceClass.length;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? colorPrimary.withValues(alpha: 0.05) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? colorPrimary : colorOutlineVariant.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(isSelected ? Icons.check_box : Icons.check_box_outline_blank, color: isSelected ? colorPrimary : colorOutline),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(data['studentName'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13), maxLines: 1),
                  Text(data['nisn'] ?? '-', style: const TextStyle(fontSize: 11, color: colorOutline)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExecutionButton() {
    return Container(
      width: 450, height: 65,
      decoration: BoxDecoration(boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 30, offset: const Offset(0, 10))]),
      child: ElevatedButton.icon(
        onPressed: _isPromoting ? null : _promoteSelectedStudents,
        style: ElevatedButton.styleFrom(backgroundColor: _isGraduationMode ? Colors.red : colorPrimary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
        icon: _isPromoting ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : Icon(_isGraduationMode ? Icons.school : Icons.bolt_rounded),
        label: Text(_isPromoting ? "Sedang Memproses..." : "${_isGraduationMode ? 'LULUSKAN' : 'MUTASI'} ${_selectedStudents.length} SISWA SEKARANG"),
      ),
    );
  }
}