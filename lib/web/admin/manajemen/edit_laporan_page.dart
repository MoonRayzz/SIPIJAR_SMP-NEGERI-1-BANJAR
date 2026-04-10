// File: lib/web/admin/manajemen/edit_laporan_page.dart
// VERSI 3.1 (FIX TEACHER FIELD & EDIT LOGIC)

// ignore_for_file: unused_field, prefer_iterable_wheretype, deprecated_member_use

import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:sipijar/web/app_colors.dart';

class EditLaporanPage extends StatefulWidget {
  final DocumentSnapshot reportDoc;

  const EditLaporanPage({super.key, required this.reportDoc});

  @override
  State<EditLaporanPage> createState() => _EditLaporanPageState();
}

class _EditLaporanPageState extends State<EditLaporanPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Data Master
  List<DocumentSnapshot> _allStudents = [];
  List<DocumentSnapshot> _allTeachers = [];
  List<DocumentSnapshot> _violationCategories = [];
  List<Map<String, dynamic>> _specificViolations = [];
  bool _isLoadingMasters = true;

  // State Form
  DocumentSnapshot? _selectedStudent;
  DocumentSnapshot? _selectedTeacher;
  DocumentSnapshot? _selectedViolationCategory;
  Map<String, dynamic>? _selectedViolation;
  String? _photoBase64;
  XFile? _selectedImageFile; 
  final _tanggalController = TextEditingController();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoadingMasters = true);
    try {
      // Ambil data master tanpa orderBy yang spesifik dulu untuk menghindari error Index jika field berbeda
      final results = await Future.wait([
        _firestore.collection('students').get(),
        _firestore.collection('teachers').get(),
        _firestore.collection('regulation_categories').get(),
      ]);

      _allStudents = results[0].docs..sort((a, b) => (a['studentName'] ?? '').compareTo(b['studentName'] ?? ''));
      
      // Handle Sorting Guru (Cek field 'teacherName' atau 'name')
      _allTeachers = results[1].docs..sort((a, b) {
        String nameA = (a.data() as Map)['teacherName'] ?? (a.data() as Map)['name'] ?? '';
        String nameB = (b.data() as Map)['teacherName'] ?? (b.data() as Map)['name'] ?? '';
        return nameA.compareTo(nameB);
      });

      _violationCategories = results[2].docs..sort((a, b) => (a['categoryName'] ?? '').compareTo(b['categoryName'] ?? ''));

      final data = widget.reportDoc.data() as Map<String, dynamic>?;
      if (data == null) return;

      // 1. Map Student Reference
      DocumentReference? studentRef = data['studentRef'] as DocumentReference?;
      if (studentRef != null) {
        try { _selectedStudent = _allStudents.firstWhere((doc) => doc.id == studentRef.id); } catch (_) {}
      }

      // 2. Map Teacher Reference
      DocumentReference? teacherRef = data['teacherRef'] as DocumentReference?;
      if (teacherRef != null) {
        try { _selectedTeacher = _allTeachers.firstWhere((doc) => doc.id == teacherRef.id); } catch (_) {}
      }

      // 3. Map Category
      String? categoryName = data['violationCategory'];
      if (categoryName != null) {
        try {
          _selectedViolationCategory = _violationCategories.firstWhere(
              (doc) => (doc.data() as Map<String, dynamic>)['categoryName'] == categoryName);
          _fetchViolationsInternal(_selectedViolationCategory!);
        } catch (_) {}
      }

      // 4. Map Specific Violation
      String? violationDesc = data['violationDescription'];
      if (violationDesc != null && _specificViolations.isNotEmpty) {
        try { _selectedViolation = _specificViolations.firstWhere((v) => v['description'] == violationDesc); } catch (_) {}
      }

      // 5. Date
      final date = (data['violationDate'] as Timestamp?)?.toDate();
      if (date != null) {
        _tanggalController.text = DateFormat('d MMMM yyyy', 'id_ID').format(date);
      }
      
      // 6. Split Photo Logic
      _photoBase64 = data['photoBase64'] as String?; 
      bool hasPhotoFlag = data['hasPhoto'] ?? false;

      if ((_photoBase64 == null || _photoBase64!.isEmpty) && hasPhotoFlag) {
        DocumentSnapshot photoSnap = await _firestore.collection('violation_photos').doc(widget.reportDoc.id).get();
        if (photoSnap.exists) {
          setState(() => _photoBase64 = (photoSnap.data() as Map)['photoBase64']);
        }
      }

    } catch (e) {
      _showSnack("Gagal memuat data: $e");
    } finally {
      if (mounted) setState(() => _isLoadingMasters = false);
    }
  }

  void _fetchViolationsInternal(DocumentSnapshot categoryDoc) {
    List<dynamic> rulesDynamic = (categoryDoc.data() as Map<String, dynamic>)['rules'] ?? [];
    List<Map<String, dynamic>> typedRules = rulesDynamic
        .where((rule) => rule is Map)
        .map((rule) => Map<String, dynamic>.from(rule as Map))
        .toList();
    typedRules.sort((a, b) => (a['description'] as String).compareTo(b['description'] as String));
    _specificViolations = typedRules;
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null && mounted) {
      final bytes = await pickedFile.readAsBytes();
      setState(() {
        _photoBase64 = base64Encode(bytes);
        _selectedImageFile = pickedFile;
      });
    }
  }

  Future<void> _updateReport() async {
    if (_selectedStudent == null || _selectedViolation == null || _selectedTeacher == null || _tanggalController.text.isEmpty) {
      _showSnack("Mohon lengkapi semua data!");
      return;
    }

    setState(() => _isSaving = true);
    try {
      final WriteBatch batch = _firestore.batch();
      DateTime reportDate = DateFormat('d MMMM yyyy', 'id_ID').parse(_tanggalController.text);

      final studentData = _selectedStudent!.data() as Map<String, dynamic>;
      final teacherData = _selectedTeacher!.data() as Map<String, dynamic>;
      final String finalTeacherName = teacherData['teacherName'] ?? teacherData['name'] ?? 'Guru';

      final int newPoints = (_selectedViolation!['points'] as num).toInt();
      
      final updatedReportData = {
        'studentRef': _selectedStudent!.reference,
        'teacherRef': _selectedTeacher!.reference,
        'studentName': studentData['studentName'],
        'className': studentData['className'] ?? '-', 
        'reportingTeacherName': finalTeacherName,
        'violationCategory': (_selectedViolationCategory!.data() as Map<String, dynamic>)['categoryName'],
        'violationDescription': _selectedViolation!['description'],
        'violationPoints': newPoints,
        'violationDate': Timestamp.fromDate(reportDate),
        'photoBase64': null, 
        'hasPhoto': (_photoBase64 != null && _photoBase64!.isNotEmpty),
      };

      batch.update(widget.reportDoc.reference, updatedReportData);

      if (_photoBase64 != null && _photoBase64!.isNotEmpty) {
        batch.set(_firestore.collection('violation_photos').doc(widget.reportDoc.id), {'photoBase64': _photoBase64});
      }

      final oldData = widget.reportDoc.data() as Map<String, dynamic>;
      final DocumentReference? oldStudentRef = oldData['studentRef'] as DocumentReference?;
      final int oldPoints = (oldData['violationPoints'] as num?)?.toInt() ?? 0;

      if (oldStudentRef?.id == _selectedStudent!.id) {
        int diff = newPoints - oldPoints;
        if (diff != 0) batch.update(_selectedStudent!.reference, {'totalViolationPoints': FieldValue.increment(diff)});
      } else {
        if (oldStudentRef != null) batch.update(oldStudentRef, {'totalViolationPoints': FieldValue.increment(-oldPoints)});
        batch.update(_selectedStudent!.reference, {'totalViolationPoints': FieldValue.increment(newPoints)});
      }

      await batch.commit();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Laporan berhasil diperbarui!")));
        Navigator.pop(context);
      }
    } catch (e) { 
      _showSnack("Gagal menyimpan: $e");
    } finally { 
      if (mounted) setState(() => _isSaving = false); 
    }
  }

  void _showSnack(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text("Edit Laporan Pelanggaran", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: colorSurfaceContainerLowest,
        foregroundColor: colorOnSurface,
        elevation: 0,
        centerTitle: false,
      ),
      body: _isLoadingMasters 
        ? const Center(child: CircularProgressIndicator()) 
        : SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionCard(
                      title: "Informasi Personil",
                      icon: Icons.person_outline_rounded,
                      child: Column(
                        children: [
                          _buildDropdown("Pilih Siswa", _selectedStudent, _allStudents, 'studentName', (val) => setState(() => _selectedStudent = val)),
                          const SizedBox(height: 16),
                          // FIX GURU PELAPOR: Menggunakan fallback 'name' jika 'teacherName' tidak ada
                          _buildTeacherDropdown("Guru Pelapor", _selectedTeacher, _allTeachers, (val) => setState(() => _selectedTeacher = val)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    _buildSectionCard(
                      title: "Detail Pelanggaran",
                      icon: Icons.gavel_rounded,
                      child: Column(
                        children: [
                          _buildDropdown("Kategori", _selectedViolationCategory, _violationCategories, 'categoryName', (val) {
                             if (val != null) {
                               setState(() {
                                 _selectedViolationCategory = val;
                                 _fetchViolationsInternal(val);
                                 _selectedViolation = null;
                               });
                             }
                          }),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<Map<String, dynamic>>(
                            value: _selectedViolation,
                            isExpanded: true,
                            decoration: _inputDeco("Jenis Pelanggaran"),
                            items: _specificViolations.map((v) => DropdownMenuItem(value: v, child: Text(v['description'], overflow: TextOverflow.ellipsis))).toList(),
                            onChanged: (val) => setState(() => _selectedViolation = val),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _tanggalController,
                            readOnly: true,
                            decoration: _inputDeco("Tanggal Kejadian").copyWith(suffixIcon: const Icon(Icons.calendar_today_rounded, size: 20)),
                            onTap: () async {
                              DateTime? picked = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
                              if (picked != null) setState(() => _tanggalController.text = DateFormat('d MMMM yyyy', 'id_ID').format(picked));
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    _buildSectionCard(
                      title: "Bukti Foto",
                      icon: Icons.image_outlined,
                      child: Column(
                        children: [
                          Container(
                            height: 250,
                            width: double.infinity,
                            decoration: BoxDecoration(color: colorSurfaceContainerLow, borderRadius: BorderRadius.circular(12), border: Border.all(color: colorOutlineVariant)),
                            child: _photoBase64 != null 
                              ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(base64Decode(_photoBase64!), fit: BoxFit.contain))
                              : const Center(child: Text("Tidak ada foto bukti", style: TextStyle(color: colorOutline))),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _pickImage,
                              icon: const Icon(Icons.photo_library_rounded),
                              label: const Text("Ganti Foto dari Galeri"),
                              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                            ),
                          )
                        ],
                      ),
                    ),
                    const SizedBox(height: 40),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _updateReport,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colorPrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                        child: _isSaving 
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Text("SIMPAN PERUBAHAN DATA", style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  Widget _buildSectionCard({required String title, required IconData icon, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16), border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.5))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: colorPrimary),
              const SizedBox(width: 12),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: colorOnSurface)),
            ],
          ),
          const SizedBox(height: 24),
          child,
        ],
      ),
    );
  }

  // Dropdown standar untuk Siswa dan Kategori
  Widget _buildDropdown(String label, DocumentSnapshot? value, List<DocumentSnapshot> items, String field, ValueChanged<DocumentSnapshot?> onChanged) {
    return DropdownButtonFormField<DocumentSnapshot>(
      value: value,
      isExpanded: true,
      decoration: _inputDeco(label),
      items: items.map((doc) => DropdownMenuItem(value: doc, child: Text((doc.data() as Map)[field] ?? '-'))).toList(),
      onChanged: onChanged,
    );
  }

  // Dropdown khusus Guru dengan pengecekan dua field (teacherName atau name)
  Widget _buildTeacherDropdown(String label, DocumentSnapshot? value, List<DocumentSnapshot> items, ValueChanged<DocumentSnapshot?> onChanged) {
    return DropdownButtonFormField<DocumentSnapshot>(
      value: value,
      isExpanded: true,
      decoration: _inputDeco(label),
      items: items.map((doc) {
        final d = doc.data() as Map;
        return DropdownMenuItem(value: doc, child: Text(d['teacherName'] ?? d['name'] ?? '-'));
      }).toList(),
      onChanged: onChanged,
    );
  }

  InputDecoration _inputDeco(String label) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(fontSize: 14, color: colorOutline),
    filled: true,
    fillColor: colorSurfaceContainerLow.withValues(alpha: 0.5),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
  );
}