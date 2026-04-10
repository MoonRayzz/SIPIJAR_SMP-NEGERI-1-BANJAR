// File: lib/web/admin/manajemen/edit_laporan_page.dart
// VERSI 2.0 (FIX PHOTO LOAD FROM SPLIT COLLECTION)
// Perbaikan:
// 1. Mengambil foto dari 'violation_photos' saat inisialisasi jika ada flag 'hasPhoto'.
// 2. Menyimpan foto kembali ke 'violation_photos' saat update (agar konsisten).

// ignore_for_file: unnecessary_import, prefer_iterable_wheretype, use_build_context_synchronously, deprecated_member_use, avoid_print

import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; // Untuk kIsWeb
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:sipijar/frontend/app_colors.dart';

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

  // --- HELPER POP-UP ---
  Future<void> _showResultDialog({required String title, required String message, bool isSuccess = false}) async {
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(isSuccess ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
                color: isSuccess ? Colors.green[600] : colorError),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
          ],
        ),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))],
      ),
    );
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoadingMasters = true);
    try {
      final results = await Future.wait([
        _firestore.collection('students').orderBy('studentName').get(),
        _firestore.collection('teachers').orderBy('name').get(),
        _firestore.collection('regulation_categories').orderBy('categoryName').get(),
      ]);

      _allStudents = results[0].docs;
      _allTeachers = results[1].docs;
      _violationCategories = results[2].docs;

      // Load Existing Data
      final data = widget.reportDoc.data() as Map<String, dynamic>?;
      if (data == null) return;

      // Student
      DocumentReference? studentRef = data['studentRef'] as DocumentReference?;
      if (studentRef != null) {
        try {
          _selectedStudent = _allStudents.firstWhere((doc) => doc.reference == studentRef);
        } catch (_) {}
      }

      // Teacher
      DocumentReference? teacherRef = data['teacherRef'] as DocumentReference?;
      if (teacherRef != null) {
        try {
          _selectedTeacher = _allTeachers.firstWhere((doc) => doc.reference == teacherRef);
        } catch (_) {}
      }

      // Category
      String? categoryName = data['violationCategory'];
      if (categoryName != null) {
        try {
          _selectedViolationCategory = _violationCategories.firstWhere(
              (doc) => (doc.data() as Map<String, dynamic>)['categoryName'] == categoryName);
          _fetchViolationsInternal(_selectedViolationCategory!);
        } catch (_) {}
      }

      // Violation Detail
      String? violationDesc = data['violationDescription'];
      if (violationDesc != null && _specificViolations.isNotEmpty) {
        try {
          _selectedViolation = _specificViolations.firstWhere((v) => v['description'] == violationDesc);
        } catch (_) {}
      }

      // Date
      final date = (data['violationDate'] as Timestamp?)?.toDate();
      _tanggalController.text = date != null
          ? DateFormat('d MMMM yyyy', 'id_ID').format(date)
          : DateFormat('d MMMM yyyy', 'id_ID').format(DateTime.now());
      
      // --- LOGIKA LOAD FOTO BARU ---
      _photoBase64 = data['photoBase64'] as String?; // Cek Legacy dulu
      bool hasPhotoFlag = data['hasPhoto'] ?? false;

      // Jika legacy kosong TAPI flag true, ambil dari split collection
      if ((_photoBase64 == null || _photoBase64!.isEmpty) && hasPhotoFlag) {
        try {
          DocumentSnapshot photoSnap = await _firestore.collection('violation_photos').doc(widget.reportDoc.id).get();
          if (photoSnap.exists) {
            _photoBase64 = photoSnap['photoBase64'];
          }
        } catch (e) {
          print("Gagal mengambil foto terpisah: $e");
        }
      }
      // -----------------------------

    } catch (e) {
      if (mounted) _showResultDialog(title: 'Error', message: 'Gagal memuat data: $e');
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

  void _fetchViolationsWithSetState(DocumentSnapshot categoryDoc) {
    _fetchViolationsInternal(categoryDoc);
    if (mounted) {
      setState(() {
        _selectedViolation = null;
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: source); // XFile
    if (pickedFile != null && mounted) {
      setState(() {
        _selectedImageFile = pickedFile;
        _photoBase64 = null; // Reset foto lama jika ada foto baru
      });
    }
  }

  // --- LOGIKA UPDATE LENGKAP (V6.0 Split Photo) ---
  Future<void> _updateReport() async {
    if (_selectedStudent == null || _selectedViolation == null || _selectedTeacher == null || 
        _tanggalController.text.isEmpty || _selectedViolationCategory == null) {
      _showResultDialog(title: 'Input Tidak Lengkap', message: 'Harap lengkapi semua data!');
      return;
    }

    DateTime? reportDate;
    try {
      reportDate = DateFormat('d MMMM yyyy', 'id_ID').parse(_tanggalController.text);
    } catch (e) {
      _showResultDialog(title: 'Error', message: 'Format tanggal salah');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final WriteBatch batch = _firestore.batch();
      
      // 1. Handle Gambar Baru (Jika ada perubahan)
      String? newImageBase64;
      if (_selectedImageFile != null) {
        final bytes = await _selectedImageFile!.readAsBytes();
        newImageBase64 = base64Encode(bytes);
      } else {
        newImageBase64 = _photoBase64; // Gunakan foto lama jika tidak diganti
      }

      // 2. Data Update Utama
      final studentData = _selectedStudent!.data() as Map<String, dynamic>;
      final teacherData = _selectedTeacher!.data() as Map<String, dynamic>;
      DocumentReference classRef = studentData['currentClassRef'] as DocumentReference;
      DocumentSnapshot classSnap = await classRef.get();
      final classData = classSnap.data() as Map<String, dynamic>;
      
      final int newPoints = (_selectedViolation!['points'] as num).toInt();
      final DocumentReference newStudentRef = _selectedStudent!.reference;

      // DATA LAPORAN (Tanpa Foto Besar)
      final updatedReportData = {
        'studentRef': newStudentRef,
        'classRef': classRef,
        'teacherRef': _selectedTeacher!.reference,
        'studentName': studentData['studentName'],
        'className': classData['className'],
        'reportingTeacherName': teacherData['name'],
        'violationCategory': (_selectedViolationCategory!.data() as Map<String, dynamic>)['categoryName'],
        'violationDescription': _selectedViolation!['description'],
        'violationPoints': newPoints,
        'violationDate': Timestamp.fromDate(reportDate),
        
        // PENTING: Kosongkan field legacy, gunakan flag
        'photoBase64': null, 
        'hasPhoto': (newImageBase64 != null && newImageBase64.isNotEmpty),
      };
      
      // 3. Batch: Update Laporan Utama
      batch.update(widget.reportDoc.reference, updatedReportData);

      // 4. Batch: Simpan Foto ke Koleksi Terpisah (Jika ada foto)
      if (newImageBase64 != null && newImageBase64.isNotEmpty) {
        final photoDocRef = _firestore.collection('violation_photos').doc(widget.reportDoc.id);
        batch.set(photoDocRef, {'photoBase64': newImageBase64});
      }

      // 5. Batch: Sinkronisasi Poin Siswa
      final oldReportData = widget.reportDoc.data() as Map<String, dynamic>;
      final DocumentReference? oldStudentRef = oldReportData['studentRef'] as DocumentReference?;
      final int oldPoints = (oldReportData['violationPoints'] as num?)?.toInt() ?? 0;

      if (oldStudentRef?.path == newStudentRef.path) {
        // Siswa Sama: Adjust selisih
        int diff = newPoints - oldPoints;
        if (diff != 0) {
          batch.update(newStudentRef, {'totalViolationPoints': FieldValue.increment(diff)});
        }
      } else {
        // Siswa Berubah
        if (oldStudentRef != null && oldPoints != 0) {
          batch.update(oldStudentRef, {'totalViolationPoints': FieldValue.increment(-oldPoints)});
        }
        if (newPoints != 0) {
          batch.update(newStudentRef, {'totalViolationPoints': FieldValue.increment(newPoints)});
        }
      }

      await batch.commit();

      if (mounted) {
        await _showResultDialog(title: 'Berhasil', message: 'Laporan diperbarui & Poin disinkronkan.', isSuccess: true);
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) _showResultDialog(title: 'Gagal', message: 'Error: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Edit Laporan', style: TextStyle(color: Colors.white)), backgroundColor: colorPrimary, iconTheme: const IconThemeData(color: Colors.white)),
      body: _isLoadingMasters ? const Center(child: CircularProgressIndicator()) : SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center( // Center agar rapi di Web
          child: Container(
            constraints: const BoxConstraints(maxWidth: 700), // Agar tidak terlalu lebar di Web
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildDropdown(
                  label: 'SISWA',
                  value: _selectedStudent,
                  items: _allStudents,
                  display: 'studentName',
                  onChanged: (val) => setState(() => _selectedStudent = val),
                ),
                const SizedBox(height: 16),
                _buildDropdown(
                  label: 'GURU',
                  value: _selectedTeacher,
                  items: _allTeachers,
                  display: 'name',
                  onChanged: (val) => setState(() => _selectedTeacher = val),
                ),
                const SizedBox(height: 16),
                _buildDropdown(
                  label: 'KATEGORI',
                  value: _selectedViolationCategory,
                  items: _violationCategories,
                  display: 'categoryName',
                  onChanged: (val) {
                    if (val != null) _fetchViolationsWithSetState(val);
                  },
                ),
                const SizedBox(height: 16),
                if (_selectedViolationCategory != null)
                  DropdownButtonFormField<Map<String, dynamic>>(
                    value: _selectedViolation,
                    decoration: _inputDeco('JENIS PELANGGARAN'),
                    isExpanded: true,
                    items: _specificViolations.map((item) => DropdownMenuItem(value: item, child: Text(item['description'], overflow: TextOverflow.ellipsis))).toList(),
                    onChanged: (val) => setState(() => _selectedViolation = val),
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _tanggalController,
                  decoration: _inputDeco('Tanggal').copyWith(suffixIcon: const Icon(Icons.calendar_today)),
                  readOnly: true,
                  onTap: () async {
                    DateTime? picked = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));
                    if (picked != null) setState(() => _tanggalController.text = DateFormat('d MMMM yyyy', 'id_ID').format(picked));
                  },
                ),
                const SizedBox(height: 24),
                const Text("FOTO BUKTI", style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Container(
                  height: 300,
                  decoration: BoxDecoration(border: Border.all(color: Colors.grey), borderRadius: BorderRadius.circular(8)),
                  child: _selectedImageFile != null 
                    ? (kIsWeb ? Image.network(_selectedImageFile!.path, fit: BoxFit.contain) : Image.file(File(_selectedImageFile!.path), fit: BoxFit.contain)) 
                    : (_photoBase64 != null && _photoBase64!.isNotEmpty ? Image.memory(base64Decode(_photoBase64!), fit: BoxFit.contain) : const Center(child: Text("Tidak ada foto"))),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.upload_file),
                  label: const Text("Ganti Foto (Galeri)"),
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: _isSaving ? null : _updateReport,
                  style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, padding: const EdgeInsets.symmetric(vertical: 20), foregroundColor: Colors.white),
                  child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text("SIMPAN PERUBAHAN"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDropdown({required String label, required DocumentSnapshot? value, required List<DocumentSnapshot> items, required String display, required ValueChanged<DocumentSnapshot?> onChanged}) {
    return DropdownButtonFormField<DocumentSnapshot>(
      value: value,
      decoration: _inputDeco(label),
      isExpanded: true,
      items: items.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return DropdownMenuItem(value: doc, child: Text(data[display] ?? '-'));
      }).toList(),
      onChanged: onChanged,
    );
  }

  InputDecoration _inputDeco(String label) {
    return InputDecoration(labelText: label, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)));
  }
}