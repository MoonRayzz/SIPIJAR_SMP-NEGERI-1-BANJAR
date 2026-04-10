// File: lib/frontend/crud/manajemen_data_pelanggaran/edit_report_page.dart
// VERSI 6.0 (OPTIMASI MOBILE - SPLIT PHOTO & MEMORY FRIENDLY)
// Fitur:
// 1. Memuat foto dari 'violation_photos' jika di main doc kosong.
// 2. Menyimpan foto baru ke koleksi terpisah untuk menjaga performa list.
// 3. Sinkronisasi Poin Siswa (tetap dipertahankan).

// ignore_for_file: avoid_print, prefer_iterable_wheretype, deprecated_member_use, use_build_context_synchronously

import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:sipijar/frontend/app_colors.dart'; // Pastikan path benar

class EditReportPage extends StatefulWidget {
  final DocumentSnapshot reportDoc;

  const EditReportPage({super.key, required this.reportDoc});

  @override
  State<EditReportPage> createState() => _EditReportPageState();
}

class _EditReportPageState extends State<EditReportPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Data Master
  List<DocumentSnapshot> _allStudents = [];
  List<DocumentSnapshot> _allTeachers = [];
  List<DocumentSnapshot> _violationCategories = [];
  List<Map<String, dynamic>> _specificViolations = [];
  bool _isLoadingMasters = true;

  // Form State
  DocumentSnapshot? _selectedStudent;
  DocumentSnapshot? _selectedTeacher;
  DocumentSnapshot? _selectedViolationCategory;
  Map<String, dynamic>? _selectedViolation;
  
  String? _photoBase64; // Foto lama (bisa null jika belum dimuat)
  bool _isPhotoLoading = false; // Indikator loading foto terpisah
  File? _selectedImageFile; // Foto baru dari galeri/kamera
  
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
      // 1. Ambil Data Master
      final results = await Future.wait([
        _firestore.collection('students').orderBy('studentName').get(),
        _firestore.collection('teachers').orderBy('name').get(),
        _firestore.collection('regulation_categories').orderBy('categoryName').get(),
      ]);

      _allStudents = results[0].docs;
      _allTeachers = results[1].docs;
      _violationCategories = results[2].docs;

      // 2. Set Nilai Awal
      final data = widget.reportDoc.data() as Map<String, dynamic>?;
      if (data == null) {
        Navigator.pop(context); 
        return;
      }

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

      // --- 3. LOGIKA LOAD FOTO (SPLIT SUPPORT) ---
      _photoBase64 = data['photoBase64'] as String?; // Cek Legacy
      bool hasPhotoFlag = data['hasPhoto'] ?? false;

      // Jika legacy kosong TAPI flag true, ambil dari split collection
      if ((_photoBase64 == null || _photoBase64!.isEmpty) && hasPhotoFlag) {
        _loadSplitPhoto(); // Panggil async terpisah agar UI Master muncul duluan
      }

    } catch (e) {
      print("Error loading data: $e");
    } finally {
      if (mounted) setState(() => _isLoadingMasters = false);
    }
  }

  // Fungsi khusus ambil foto agar tidak blocking UI utama
  Future<void> _loadSplitPhoto() async {
    if (!mounted) return;
    setState(() => _isPhotoLoading = true);
    
    try {
      DocumentSnapshot photoSnap = await _firestore.collection('violation_photos').doc(widget.reportDoc.id).get();
      if (photoSnap.exists) {
        if (mounted) {
          setState(() {
            _photoBase64 = photoSnap['photoBase64'];
          });
        }
      }
    } catch (e) {
      print("Gagal ambil foto terpisah: $e");
    } finally {
      if (mounted) setState(() => _isPhotoLoading = false);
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
    final pickedFile = await picker.pickImage(source: source);
    if (pickedFile != null && mounted) {
      setState(() {
        _selectedImageFile = File(pickedFile.path);
        _photoBase64 = null; // Hapus preview lama agar yang baru muncul
      });
    }
  }

  // --- LOGIKA UPDATE OPTIMAL (SPLIT SAVE) ---
  Future<void> _updateReport() async {
    if (_selectedStudent == null || _selectedViolation == null || _selectedTeacher == null || 
        _tanggalController.text.isEmpty || _selectedViolationCategory == null) {
      _showResultDialog(title: 'Data Kurang', message: 'Mohon lengkapi semua data wajib!');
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
      
      // 1. Proses Gambar Baru (Kompresi)
      String? newImageBase64;
      if (_selectedImageFile != null) {
        final compressedBytes = await FlutterImageCompress.compressWithFile(
            _selectedImageFile!.path, quality: 60); // Kualitas 60% cukup untuk mobile
        if (compressedBytes != null) {
          newImageBase64 = base64Encode(compressedBytes);
        }
      } else {
        newImageBase64 = _photoBase64; // Pakai foto lama jika tidak diganti
      }

      // 2. Data Laporan (Versi Ringan)
      final studentData = _selectedStudent!.data() as Map<String, dynamic>;
      final teacherData = _selectedTeacher!.data() as Map<String, dynamic>;
      DocumentReference classRef = studentData['currentClassRef'] as DocumentReference;
      DocumentSnapshot classSnap = await classRef.get();
      final classData = classSnap.data() as Map<String, dynamic>;
      
      final int newPoints = (_selectedViolation!['points'] as num).toInt();
      final DocumentReference newStudentRef = _selectedStudent!.reference;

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
        
        // PENTING: Jangan simpan Base64 di sini lagi!
        'photoBase64': null, 
        'hasPhoto': (newImageBase64 != null && newImageBase64.isNotEmpty),
      };
      
      // 3. Batch: Update Laporan Utama
      batch.update(widget.reportDoc.reference, updatedReportData);

      // 4. Batch: Simpan Foto ke Koleksi Terpisah (Jika ada)
      if (newImageBase64 != null && newImageBase64.isNotEmpty) {
        final photoDocRef = _firestore.collection('violation_photos').doc(widget.reportDoc.id);
        batch.set(photoDocRef, {'photoBase64': newImageBase64});
      }

      // 5. Batch: Sinkronisasi Poin
      final oldReportData = widget.reportDoc.data() as Map<String, dynamic>;
      final DocumentReference? oldStudentRef = oldReportData['studentRef'] as DocumentReference?;
      final int oldPoints = (oldReportData['violationPoints'] as num?)?.toInt() ?? 0;

      if (oldStudentRef?.path == newStudentRef.path) {
        int diff = newPoints - oldPoints;
        if (diff != 0) {
          batch.update(newStudentRef, {'totalViolationPoints': FieldValue.increment(diff)});
        }
      } else {
        if (oldStudentRef != null && oldPoints != 0) {
          batch.update(oldStudentRef, {'totalViolationPoints': FieldValue.increment(-oldPoints)});
        }
        if (newPoints != 0) {
          batch.update(newStudentRef, {'totalViolationPoints': FieldValue.increment(newPoints)});
        }
      }

      await batch.commit();

      if (mounted) {
        await _showResultDialog(title: 'Berhasil', message: 'Data berhasil diperbarui!', isSuccess: true);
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
      backgroundColor: colorBackground,
      appBar: AppBar(title: const Text('Edit Laporan Pelanggaran', style: TextStyle(color: Colors.white)), backgroundColor: colorPrimary, iconTheme: const IconThemeData(color: Colors.white)),
      body: _isLoadingMasters ? const Center(child: CircularProgressIndicator()) : SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildDropdownSearchable(label: 'SISWA', items: _allStudents, selectedValue: _selectedStudent, displayField: 'studentName', onChanged: (value) => setState(() => _selectedStudent = value), searchHint: 'Cari Nama Siswa...'),
            const SizedBox(height: 16),
            _buildDropdownFromSnapshots('GURU PELAPOR', _allTeachers, _selectedTeacher, 'name', (value) => setState(() => _selectedTeacher = value)),
            const SizedBox(height: 16),
            _buildDropdownFromSnapshots('KATEGORI PELANGGARAN', _violationCategories, _selectedViolationCategory, 'categoryName', (value) { if (value != null) _fetchViolationsWithSetState(value); }),
            const SizedBox(height: 16),
            if (_selectedViolationCategory != null) ...[
              _buildDropdownFromMaps('JENIS PELANGGARAN', _specificViolations, _selectedViolation, 'description', (value) => setState(() => _selectedViolation = value)),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _tanggalController,
              decoration: _buildInputDecoration('Tanggal Pelanggaran').copyWith(suffixIcon: Icon(Icons.calendar_today, color: colorAccent)),
              readOnly: true,
              onTap: () async {
                DateTime? pickedDate = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));
                if (pickedDate != null) setState(() => _tanggalController.text = DateFormat('d MMMM yyyy', 'id_ID').format(pickedDate));
              },
            ),
            const SizedBox(height: 24),
            const Text("UBAH FOTO BUKTI", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              height: 200,
              decoration: BoxDecoration(border: Border.all(color: colorAccent), borderRadius: BorderRadius.circular(12)),
              child: ClipRRect(borderRadius: BorderRadius.circular(11), child: _buildImageView()),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                OutlinedButton.icon(icon: const Icon(Icons.camera_alt), label: const Text('Kamera'), style: OutlinedButton.styleFrom(foregroundColor: colorPrimary, side: const BorderSide(color: colorPrimary)), onPressed: () => _pickImage(ImageSource.camera)),
                OutlinedButton.icon(icon: const Icon(Icons.photo_library), label: const Text('Galeri'), style: OutlinedButton.styleFrom(foregroundColor: colorPrimary, side: const BorderSide(color: colorPrimary)), onPressed: () => _pickImage(ImageSource.gallery)),
              ],
            ),
            const SizedBox(height: 30),
            _isSaving 
              ? const Center(child: CircularProgressIndicator()) 
              : ElevatedButton.icon(icon: const Icon(Icons.save, color: Colors.white), label: const Text('Simpan Perubahan', style: TextStyle(color: Colors.white)), onPressed: _updateReport, style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16), backgroundColor: colorPrimary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
          ],
        ),
      ),
    );
  }

  // --- WIDGET BUILDER ---
  Widget _buildDropdownFromSnapshots(String label, List<DocumentSnapshot> items, DocumentSnapshot? selectedValue, String displayField, ValueChanged<DocumentSnapshot?> onChanged) {
    return DropdownButtonFormField<DocumentSnapshot>(decoration: _buildInputDecoration(label), value: selectedValue, hint: Text('Pilih $label *'), isExpanded: true, items: items.map((doc) => DropdownMenuItem(value: doc, child: Text((doc.data() as Map<String, dynamic>)[displayField] ?? '-'))).toList(), onChanged: onChanged);
  }

  Widget _buildDropdownFromMaps(String label, List<Map<String, dynamic>> items, Map<String, dynamic>? selectedValue, String displayField, ValueChanged<Map<String, dynamic>?> onChanged) {
    return DropdownButtonFormField<Map<String, dynamic>>(decoration: _buildInputDecoration(label), value: selectedValue, hint: Text('Pilih $label *'), isExpanded: true, items: items.map((item) => DropdownMenuItem(value: item, child: Text(item[displayField] ?? '-'))).toList(), onChanged: onChanged);
  }

  Widget _buildDropdownSearchable({required String label, required List<DocumentSnapshot> items, required DocumentSnapshot? selectedValue, required String displayField, required ValueChanged<DocumentSnapshot?> onChanged, required String searchHint}) {
    String buttonText = selectedValue != null ? (selectedValue.data() as Map<String, dynamic>)[displayField] ?? '-' : 'Pilih $label *';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('$label *', style: TextStyle(color: Colors.grey[700], fontSize: 12)), const SizedBox(height: 4), OutlinedButton(style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15), side: BorderSide(color: colorAccent), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), alignment: Alignment.centerLeft), onPressed: () async { final result = await showDialog<DocumentSnapshot>(context: context, builder: (ctx) => _SearchableDropdownDialog(items: items, displayField: displayField, searchHint: searchHint, title: 'Pilih $label')); if (result != null) onChanged(result); }, child: Text(buttonText, style: TextStyle(color: selectedValue != null ? Colors.black87 : Colors.grey[600], overflow: TextOverflow.ellipsis)))]);
  }

  InputDecoration _buildInputDecoration(String label) {
    return InputDecoration(labelText: '$label *', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: colorAccent)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: colorPrimary, width: 2)), contentPadding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 15.0));
  }

  Widget _buildImageView() {
    if (_isPhotoLoading) return const Center(child: CircularProgressIndicator());
    if (_selectedImageFile != null) return Image.file(_selectedImageFile!, fit: BoxFit.contain);
    if (_photoBase64 != null && _photoBase64!.isNotEmpty) {
      try { return Image.memory(base64Decode(_photoBase64!), fit: BoxFit.contain); } catch (_) { return const Center(child: Text('Error Gambar')); }
    }
    return const Center(child: Text('Tidak ada foto bukti'));
  }
}

// Widget Dialog Searchable (Sama seperti sebelumnya)
class _SearchableDropdownDialog extends StatefulWidget {
  final List<DocumentSnapshot> items;
  final String displayField;
  final String searchHint;
  final String title;
  const _SearchableDropdownDialog({required this.items, required this.displayField, required this.searchHint, required this.title});
  @override _SearchableDropdownDialogState createState() => _SearchableDropdownDialogState();
}
class _SearchableDropdownDialogState extends State<_SearchableDropdownDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<DocumentSnapshot> _filteredItems = [];
  @override void initState() { super.initState(); _filteredItems = widget.items; _searchController.addListener(() => setState(() => _filteredItems = widget.items.where((i) => (i.data() as Map)[widget.displayField].toString().toLowerCase().contains(_searchController.text.toLowerCase())).toList())); }
  @override Widget build(BuildContext context) {
    return AlertDialog(title: Text(widget.title), content: SizedBox(width: double.maxFinite, child: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: _searchController, decoration: InputDecoration(hintText: widget.searchHint, prefixIcon: const Icon(Icons.search))), const SizedBox(height: 10), Expanded(child: ListView.builder(shrinkWrap: true, itemCount: _filteredItems.length, itemBuilder: (context, index) { final item = _filteredItems[index]; return ListTile(title: Text((item.data() as Map)[widget.displayField]), onTap: () => Navigator.pop(context, item)); }))])), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal'))]);
  }
}