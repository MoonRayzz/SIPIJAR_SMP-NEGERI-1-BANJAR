// File: lib/frontend/crud/manajemen_data_pelanggaran/edit_report_page.dart
// VERSI 5.0 (OPTIMASI EDIT & SINKRONISASI POIN)
// 1. (V4.0) Menggunakan `_showResultDialog` untuk semua notifikasi.
// 2. (V5.0) Mengubah `_updateReport` secara fundamental untuk menggunakan `WriteBatch`.
// 3. (V5.0) `_updateReport` sekarang menangani 2 skenario:
//    a. Siswa tetap sama: Menghitung selisih poin (poinBaru - poinLama)
//       dan meng-increment selisih tsb ke `totalViolationPoints` siswa.
//    b. Siswa diubah: Mengurangi `totalViolationPoints` (decrement)
//       dari siswa LAMA, dan menambah `totalViolationPoints` (increment)
//       ke siswa BARU.
// 4. (V5.0) Semua operasi (update laporan, update siswa lama, update siswa baru)
//    dijalankan dalam satu `WriteBatch` atomik.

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

  // --- State untuk menyimpan data master (dropdown) ---
  List<DocumentSnapshot> _allStudents = [];
  List<DocumentSnapshot> _allTeachers = [];
  List<DocumentSnapshot> _violationCategories = [];
  List<Map<String, dynamic>> _specificViolations = [];
  bool _isLoadingMasters = true; // Loading data master

  // --- State untuk menyimpan nilai terpilih ---
  DocumentSnapshot? _selectedStudent;
  DocumentSnapshot? _selectedTeacher;
  DocumentSnapshot? _selectedViolationCategory;
  Map<String, dynamic>? _selectedViolation;
  String? _photoBase64; // Base64 foto yang sudah ada
  File? _selectedImageFile; // File foto baru yang dipilih
  final _tanggalController = TextEditingController();
  bool _isSaving = false; // Loading saat menyimpan

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  // --- FUNGSI HELPER POP-UP ---
  Future<void> _showResultDialog({
    required String title,
    required String message,
    bool isSuccess = false,
  }) async {
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              isSuccess
                  ? Icons.check_circle_outline_rounded
                  : Icons.error_outline_rounded,
              color: isSuccess ? Colors.green[600] : colorError,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 18)),
            ),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
  // --- AKHIR FUNGSI HELPER POP-UP ---

  // Fungsi untuk memuat data master DAN data laporan awal
  Future<void> _loadInitialData() async {
    setState(() => _isLoadingMasters = true);
    try {
      // 1. Ambil data master
      final studentsFuture =
          _firestore.collection('students').orderBy('studentName').get();
      final teachersFuture =
          _firestore.collection('teachers').orderBy('name').get();
      final categoriesFuture = _firestore
          .collection('regulation_categories')
          .orderBy('categoryName')
          .get();

      final results =
          await Future.wait([studentsFuture, teachersFuture, categoriesFuture]);

      _allStudents = (results[0] as QuerySnapshot).docs;
      _allTeachers = (results[1] as QuerySnapshot).docs;
      _violationCategories = (results[2] as QuerySnapshot).docs;

      // 2. Set nilai awal dari reportDoc
      final data = widget.reportDoc.data() as Map<String, dynamic>?;
      if (data == null) {
        if (mounted) {
          _showResultDialog(
            title: 'Error',
            message: 'Data laporan tidak valid!',
          );
          Navigator.of(context).pop();
        }
        return;
      }

      // Cari student awal
      DocumentReference? studentRef = data['studentRef'] as DocumentReference?;
      if (studentRef != null) {
        try {
          _selectedStudent =
              _allStudents.firstWhere((doc) => doc.reference == studentRef);
        } catch (e) {
          print("Siswa awal tidak ditemukan: $e");
        }
      }

      // Cari teacher awal
      DocumentReference? teacherRef = data['teacherRef'] as DocumentReference?;
      if (teacherRef != null) {
        try {
          _selectedTeacher =
              _allTeachers.firstWhere((doc) => doc.reference == teacherRef);
        } catch (e) {
          print("Guru awal tidak ditemukan: $e");
        }
      }

      // Cari kategori awal & fetch violations
      String? categoryName = data['violationCategory'];
      if (categoryName != null) {
        try {
          _selectedViolationCategory = _violationCategories.firstWhere(
              (doc) =>
                  (doc.data() as Map<String, dynamic>)['categoryName'] ==
                  categoryName);
          _fetchViolationsInternal(_selectedViolationCategory!);
        } catch (e) {
          print("Kategori awal tidak ditemukan: $e");
        }
      }

      // Cari violation awal
      String? violationDesc = data['violationDescription'];
      if (violationDesc != null && _specificViolations.isNotEmpty) {
        try {
          _selectedViolation = _specificViolations
              .firstWhere((v) => v['description'] == violationDesc);
        } catch (e) {
          print("Jenis pelanggaran awal tidak ditemukan: $e");
        }
      }

      // Set tanggal awal
      final date = (data['violationDate'] as Timestamp?)?.toDate();
      _tanggalController.text = date != null
          ? DateFormat('d MMMM yyyy', 'id_ID').format(date)
          : DateFormat('d MMMM yyyy', 'id_ID').format(DateTime.now());

      // Set foto awal
      _photoBase64 = data['photoBase64'] as String?;
    } catch (e) {
      print("Error loading initial data: $e");
      if (mounted) {
        _showResultDialog(
          title: 'Gagal Memuat Data',
          message: 'Gagal memuat data master: $e',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingMasters = false);
    }
  }

  // Fungsi fetch jenis pelanggaran INTERNAL (tanpa setState)
  void _fetchViolationsInternal(DocumentSnapshot categoryDoc) {
    List<dynamic> rulesDynamic =
        (categoryDoc.data() as Map<String, dynamic>)['rules'] ?? [];
    List<Map<String, dynamic>> typedRules = rulesDynamic
        .where((rule) => rule is Map)
        .map((rule) => Map<String, dynamic>.from(rule as Map))
        .toList();
    typedRules.sort((a, b) =>
        (a['description'] as String).compareTo(b['description'] as String));
    _specificViolations = typedRules; // Update state variable directly
  }

  // Fungsi fetch jenis pelanggaran (dengan setState, dipanggil onChanged)
  void _fetchViolationsWithSetState(DocumentSnapshot categoryDoc) {
    List<dynamic> rulesDynamic =
        (categoryDoc.data() as Map<String, dynamic>)['rules'] ?? [];
    List<Map<String, dynamic>> typedRules = rulesDynamic
        .where((rule) => rule is Map)
        .map((rule) => Map<String, dynamic>.from(rule as Map))
        .toList();
    typedRules.sort((a, b) =>
        (a['description'] as String).compareTo(b['description'] as String));

    // Set state di sini
    if (mounted) {
      setState(() {
        _specificViolations = typedRules;
        _selectedViolation = null; // Reset pilihan jenis saat kategori berubah
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: source);
    if (pickedFile != null && mounted) {
      setState(() {
        _selectedImageFile = File(pickedFile.path);
        _photoBase64 = null;
      });
    }
  }

  // --- FUNGSI UPDATE YANG SUDAH LENGKAP (V5.0) ---
  Future<void> _updateReport() async {
    if (_selectedStudent == null ||
        _selectedViolation == null ||
        _selectedTeacher == null ||
        _tanggalController.text.isEmpty ||
        _selectedViolationCategory == null) {
      _showResultDialog(
        title: 'Input Tidak Lengkap',
        message: 'Harap lengkapi semua data!',
      );
      return;
    }

    DateTime? reportDate;
    try {
      reportDate =
          DateFormat('d MMMM yyyy', 'id_ID').parse(_tanggalController.text);
    } catch (e) {
      _showResultDialog(
        title: 'Format Tanggal Salah',
        message: 'Format tanggal tidak valid!',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      // Buat WriteBatch
      final WriteBatch batch = _firestore.batch();
      
      // 1. Siapkan data gambar baru (jika ada)
      String? newImageBase64 = _photoBase64;
      if (_selectedImageFile != null) {
        final compressedBytes = await FlutterImageCompress.compressWithFile(
            _selectedImageFile!.path,
            quality: 70);
        if (compressedBytes != null) {
          newImageBase64 = base64Encode(compressedBytes);
        }
      }

      // 2. Siapkan data laporan yang akan diupdate
      final studentData = _selectedStudent!.data() as Map<String, dynamic>;
      final teacherData = _selectedTeacher!.data() as Map<String, dynamic>;
      DocumentReference classRef =
          studentData['currentClassRef'] as DocumentReference;
      DocumentSnapshot classSnap = await classRef.get();
      final classData = classSnap.data() as Map<String, dynamic>;
      
      final int newPoints = (_selectedViolation!['points'] as num).toInt();
      final DocumentReference newStudentRef = _selectedStudent!.reference;

      final updatedData = {
        'studentRef': newStudentRef,
        'classRef': classRef,
        'teacherRef': _selectedTeacher!.reference,
        'studentName': studentData['studentName'],
        'className': classData['className'],
        'reportingTeacherName': teacherData['name'],
        'violationCategory':
            (_selectedViolationCategory!.data() as Map<String, dynamic>)['categoryName'],
        'violationDescription': _selectedViolation!['description'],
        'violationPoints': newPoints, // Poin baru
        'violationDate': Timestamp.fromDate(reportDate),
        'photoBase64': newImageBase64,
      };
      
      // 3. Tambahkan operasi Update Laporan ke batch
      final DocumentReference reportRef = _firestore
          .collection('violation_reports')
          .doc(widget.reportDoc.id);
      batch.update(reportRef, updatedData);

      // 4. Siapkan logika update poin siswa
      final oldReportData = widget.reportDoc.data() as Map<String, dynamic>;
      final DocumentReference? oldStudentRef =
          oldReportData['studentRef'] as DocumentReference?;
      final int oldPoints = (oldReportData['violationPoints'] as num?)?.toInt() ?? 0;

      // 5. Tentukan skenario dan tambahkan operasi update poin ke batch
      if (oldStudentRef?.path == newStudentRef.path) {
        // SKENARIO 1: Siswa tetap sama
        int pointDifference = newPoints - oldPoints;
        if (pointDifference != 0) {
          print("Siswa sama. Menyesuaikan poin: $pointDifference");
          batch.update(newStudentRef,
              {'totalViolationPoints': FieldValue.increment(pointDifference)});
        }
      } else {
        // SKENARIO 2: Siswa diubah
        print("Siswa berubah.");
        // Kurangi poin dari siswa lama (jika ada)
        if (oldStudentRef != null && oldPoints != 0) {
          print("Mengurangi $oldPoints poin dari siswa lama ${oldStudentRef.id}");
          batch.update(oldStudentRef,
              {'totalViolationPoints': FieldValue.increment(-oldPoints)});
        }
        // Tambah poin ke siswa baru
        if (newPoints != 0) {
          print("Menambah $newPoints poin ke siswa baru ${newStudentRef.id}");
          batch.update(newStudentRef,
              {'totalViolationPoints': FieldValue.increment(newPoints)});
        }
      }

      // 6. Commit semua operasi (update laporan + update siswa)
      await batch.commit();

      if (mounted) {
        _showResultDialog(
          title: 'Berhasil',
          message: 'Laporan berhasil diperbarui dan poin siswa telah disinkronkan!',
          isSuccess: true,
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        _showResultDialog(
          title: 'Gagal',
          message: 'Gagal memperbarui: $e',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
  // --- AKHIR FUNGSI ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('Edit Laporan Pelanggaran',
            style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoadingMasters
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDropdownSearchable(
                      label: 'SISWA',
                      items: _allStudents,
                      selectedValue: _selectedStudent,
                      displayField: 'studentName',
                      onChanged: (value) =>
                          setState(() => _selectedStudent = value),
                      searchHint: 'Cari Nama Siswa...'),
                  const SizedBox(height: 16),
                  _buildDropdownFromSnapshots(
                      'GURU PELAPOR',
                      _allTeachers,
                      _selectedTeacher,
                      'name',
                      (value) => setState(() => _selectedTeacher = value)),
                  const SizedBox(height: 16),
                  _buildDropdownFromSnapshots(
                      'KATEGORI PELANGGARAN',
                      _violationCategories,
                      _selectedViolationCategory,
                      'categoryName', (value) {
                    if (value != null) {
                      // Panggil versi dengan setState saat user mengubah
                      _fetchViolationsWithSetState(value);
                    }
                  }),
                  const SizedBox(height: 16),
                  if (_selectedViolationCategory != null) ...[
                    _buildDropdownFromMaps(
                        'JENIS PELANGGARAN',
                        _specificViolations,
                        _selectedViolation,
                        'description',
                        (value) => setState(() => _selectedViolation = value)),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    controller: _tanggalController,
                    decoration: InputDecoration(
                      labelText: 'Tanggal Pelanggaran *',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: colorAccent)),
                      focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: colorPrimary, width: 2)),
                      suffixIcon:
                          Icon(Icons.calendar_today, color: colorAccent),
                    ),
                    readOnly: true,
                    onTap: () async {
                      DateTime initialDate = DateTime.now();
                      try {
                        initialDate = DateFormat('d MMMM yyyy', 'id_ID')
                            .parse(_tanggalController.text);
                      } catch (e) {
                        print("Could not parse initial date, using today.");
                      }

                      DateTime? pickedDate = await showDatePicker(
                          context: context,
                          initialDate: initialDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100));
                      if (pickedDate != null && mounted) {
                        setState(() => _tanggalController.text =
                            DateFormat('d MMMM yyyy', 'id_ID')
                                .format(pickedDate));
                      }
                    },
                  ),
                  const SizedBox(height: 24),
                  const Text("UBAH FOTO BUKTI",
                      style: TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    height: 200,
                    decoration: BoxDecoration(
                        border: Border.all(color: colorAccent),
                        borderRadius: BorderRadius.circular(12)),
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: _buildImageView()),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      OutlinedButton.icon(
                          icon: const Icon(Icons.camera_alt),
                          label: const Text('Kamera'),
                          style: OutlinedButton.styleFrom(
                              foregroundColor: colorPrimary,
                              side: const BorderSide(color: colorPrimary)),
                          onPressed: () => _pickImage(ImageSource.camera)),
                      OutlinedButton.icon(
                          icon: const Icon(Icons.photo_library),
                          label: const Text('Galeri'),
                          style: OutlinedButton.styleFrom(
                              foregroundColor: colorPrimary,
                              side: const BorderSide(color: colorPrimary)),
                          onPressed: () => _pickImage(ImageSource.gallery)),
                    ],
                  ),
                  const SizedBox(height: 30),
                  _isSaving
                      ? const Center(child: CircularProgressIndicator())
                      : ElevatedButton.icon(
                          icon: const Icon(Icons.save, color: Colors.white),
                          label: const Text('Simpan Perubahan',
                              style: TextStyle(color: Colors.white)),
                          onPressed: _updateReport,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            backgroundColor: colorPrimary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                ],
              ),
            ),
    );
  }

  Widget _buildDropdownFromSnapshots(
      String label,
      List<DocumentSnapshot> items,
      DocumentSnapshot? selectedValue,
      String displayField,
      ValueChanged<DocumentSnapshot?> onChanged) {
    return DropdownButtonFormField<DocumentSnapshot>(
      decoration: _buildInputDecoration(label),
      value: selectedValue,
      hint: Text('Pilih $label *'),
      isExpanded: true,
      items: items.map((DocumentSnapshot doc) {
        final data = doc.data() as Map<String, dynamic>?;
        final displayText =
            data?[displayField]?.toString() ?? 'Error: Data null';
        return DropdownMenuItem<DocumentSnapshot>(
            value: doc, child: Text(displayText));
      }).toList(),
      onChanged: onChanged,
      validator: (value) => value == null ? '$label wajib diisi' : null,
    );
  }

  Widget _buildDropdownFromMaps(
      String label,
      List<Map<String, dynamic>> items,
      Map<String, dynamic>? selectedValue,
      String displayField,
      ValueChanged<Map<String, dynamic>?> onChanged) {
    return DropdownButtonFormField<Map<String, dynamic>>(
      decoration: _buildInputDecoration(label),
      value: selectedValue,
      hint: Text('Pilih $label *'),
      isExpanded: true,
      items: items.map((Map<String, dynamic> item) {
        final text = item[displayField]?.toString() ?? 'Error';
        return DropdownMenuItem<Map<String, dynamic>>(
            value: item,
            child: Text(text, overflow: TextOverflow.ellipsis));
      }).toList(),
      onChanged: onChanged,
      validator: (value) => value == null ? '$label wajib diisi' : null,
    );
  }

  Widget _buildDropdownSearchable({
    required String label,
    required List<DocumentSnapshot> items,
    required DocumentSnapshot? selectedValue,
    required String displayField,
    required ValueChanged<DocumentSnapshot?> onChanged,
    required String searchHint,
  }) {
    String buttonText = 'Pilih $label *'; // Default
    if (selectedValue != null) {
      final data = selectedValue.data() as Map<String, dynamic>?;
      buttonText = data?[displayField]?.toString() ?? 'Error: Field null';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label *', style: TextStyle(color: Colors.grey[700], fontSize: 12)),
        const SizedBox(height: 4),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
            side: BorderSide(color: colorAccent),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            alignment: Alignment.centerLeft,
          ),
          onPressed: () async {
            final DocumentSnapshot? result =
                await showDialog<DocumentSnapshot>(
              context: context,
              builder: (BuildContext context) {
                return _SearchableDropdownDialog(
                  items: items,
                  displayField: displayField,
                  searchHint: searchHint,
                  title: 'Pilih $label',
                );
              },
            );
            if (result != null) {
              onChanged(result);
            }
          },
          child: Text(
            buttonText,
            style: TextStyle(
              color: selectedValue != null ? Colors.black87 : Colors.grey[600],
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }

  InputDecoration _buildInputDecoration(String label) {
    return InputDecoration(
      labelText: '$label *',
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorAccent)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: colorPrimary, width: 2)),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12.0, vertical: 15.0),
    );
  }

  Widget _buildImageView() {
    if (_selectedImageFile != null) {
      return Image.file(_selectedImageFile!, fit: BoxFit.contain);
    }
    if (_photoBase64 != null && _photoBase64!.isNotEmpty) {
      try {
        return Image.memory(base64Decode(_photoBase64!), fit: BoxFit.contain);
      } catch (e) {
        print("Error decoding base64 image: $e");
        return const Center(
            child: Text('Error: Format gambar tidak valid',
                style: TextStyle(color: colorError)));
      }
    }
    return const Center(child: Text('Tidak ada foto bukti'));
  }
}

// --- WIDGET DIALOG SEARCHABLE (TIDAK BERUBAH) ---
class _SearchableDropdownDialog extends StatefulWidget {
  final List<DocumentSnapshot> items;
  final String displayField;
  final String searchHint;
  final String title;

  const _SearchableDropdownDialog({
    required this.items,
    required this.displayField,
    required this.searchHint,
    required this.title,
  });

  @override
  _SearchableDropdownDialogState createState() =>
      _SearchableDropdownDialogState();
}

class _SearchableDropdownDialogState extends State<_SearchableDropdownDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<DocumentSnapshot> _filteredItems = [];

  @override
  void initState() {
    super.initState();
    _filteredItems = widget.items;
    _searchController.addListener(_filterItems);
  }

  @override
  void dispose() {
    _searchController.removeListener(_filterItems);
    _searchController.dispose();
    super.dispose();
  }

  void _filterItems() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredItems = widget.items.where((item) {
        final data = item.data() as Map<String, dynamic>?;
        final name = data?[widget.displayField]?.toString().toLowerCase() ?? '';
        return name.contains(query);
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: widget.searchHint,
                prefixIcon: const Icon(Icons.search),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(
                    vertical: 10.0, horizontal: 12.0),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _filteredItems.isEmpty
                  ? const Center(child: Text('Tidak ada hasil'))
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: _filteredItems.length,
                      itemBuilder: (BuildContext context, int index) {
                        final item = _filteredItems[index];
                        final data = item.data() as Map<String, dynamic>?;
                        final displayText =
                            data?[widget.displayField]?.toString() ?? 'Error';
                        return ListTile(
                          title: Text(displayText),
                          onTap: () {
                            Navigator.of(context).pop(item);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
      ],
    );
  }
}