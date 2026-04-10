// File: lib/frontend/crud/master_data/class_master_page.dart
// VERSI 3.0 (FITUR TAMBAH & HAPUS)
// 1. (V2.0) Menggunakan `_showResultDialog` untuk semua notifikasi.
// 2. (V3.0) Menambahkan `FloatingActionButton` untuk memanggil `_showFormDialog()`
//    dalam mode "Tambah Kelas Baru".
// 3. (V3.0) Memodifikasi `_showFormDialog` agar menerima `DocumentSnapshot? classDoc` (nullable)
//    dan bisa menangani logika 'Tambah' (jika null) atau 'Edit' (jika tidak null).
// 4. (V3.0) Menambahkan `IconButton` hapus pada setiap `ListTile`.
// 5. (V3.0) Menambahkan fungsi `_deleteClass(DocumentSnapshot classDoc)` baru.
// 6. (V3.0) Fungsi `_deleteClass` memiliki dialog konfirmasi (sesuai permintaan)
//    untuk mencegah penghapusan yang tidak disengaja dan memberi peringatan
//    tentang siswa yang mungkin terkait.

// ignore_for_file: avoid_print, deprecated_member_use, use_build_context_synchronously

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart'; // Pastikan path ini benar

class ClassMasterPage extends StatefulWidget {
  const ClassMasterPage({super.key});

  @override
  State<ClassMasterPage> createState() => _ClassMasterPageState();
}

class _ClassMasterPageState extends State<ClassMasterPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<DocumentSnapshot> _teachers = [];
  bool _isLoadingTeachers = true;

  @override
  void initState() {
    super.initState();
    _fetchTeachers();
  }

  // --- FUNGSI HELPER BARU UNTUK POP-UP ---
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

  Future<void> _fetchTeachers() async {
    // Set loading true at the beginning
    if (!_isLoadingTeachers) setState(() => _isLoadingTeachers = true);
    try {
      var teacherSnapshot =
          await _firestore.collection('teachers').orderBy('name').get();
      if (mounted) {
        setState(() {
          _teachers = teacherSnapshot.docs;
          _isLoadingTeachers = false; // Set false only on success
        });
      }
    } catch (e) {
      print("Error fetching teachers: $e");
      if (mounted) {
        // Ensure loading is set to false even on error
        setState(() => _isLoadingTeachers = false);
        // --- PERUBAHAN: GANTI SnackBar ---
        _showResultDialog(
          title: 'Gagal Memuat',
          message: 'Gagal memuat data guru: $e',
        );
        // --- AKHIR PERUBAHAN ---
      }
    }
  }

  // --- PERUBAHAN SIGNATUR: Menerima DocumentSnapshot? (nullable) ---
  void _showFormDialog([DocumentSnapshot? classDoc]) {
    var classData = classDoc?.data() as Map<String, dynamic>?;

    // Set controller berdasarkan mode Tambah (null) atau Edit
    final classNameController =
        TextEditingController(text: classData?['className'] ?? '');
    final gradeLevelController =
        TextEditingController(text: classData?['gradeLevel'] ?? '');
    final phoneController =
        TextEditingController(text: classData?['homeroomTeacherPhone'] ?? '');

    DocumentReference? currentTeacherRef =
        classData?['homeroomTeacherRef'] as DocumentReference?;
    DocumentSnapshot? selectedTeacher;

    if (currentTeacherRef != null && _teachers.isNotEmpty) {
      try {
        selectedTeacher = _teachers.firstWhere(
          (doc) => doc.reference == currentTeacherRef,
        );
      } catch (e) {
        print(
            "Wali kelas saat ini (ref: ${currentTeacherRef.id}) tidak ditemukan dalam daftar guru. Error: $e");
        selectedTeacher = null;
      }
    } else if (_teachers.isEmpty && currentTeacherRef != null) {
      print("Warning: Daftar guru kosong, tidak dapat mencocokkan wali kelas.");
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              // --- PERUBAHAN: Judul dinamis ---
              title: Text(classDoc == null ? 'Tambah Kelas Baru' : 'Edit Data Kelas'),
              // --- AKHIR PERUBAHAN ---
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: classNameController,
                      decoration:
                          const InputDecoration(labelText: 'Nama Kelas *'),
                    ),
                    TextField(
                      controller: gradeLevelController,
                      decoration: const InputDecoration(
                          labelText: 'Tingkat (Contoh: VII, VIII, IX) *'),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<DocumentSnapshot>(
                      value: selectedTeacher,
                      isExpanded: true,
                      hint: const Text('Pilih Wali Kelas *'),
                      items: _teachers.map((DocumentSnapshot teacher) {
                        final teacherName =
                            (teacher.data() as Map<String, dynamic>?)?['name'] ??
                                'Nama Guru?';
                        return DropdownMenuItem<DocumentSnapshot>(
                          value: teacher,
                          child: Text(teacherName),
                        );
                      }).toList(),
                      onChanged: (DocumentSnapshot? newValue) {
                        setDialogState(() {
                          selectedTeacher = newValue;
                          phoneController.text = (newValue?.data()
                                  as Map<String, dynamic>?)?['phone'] ??
                              '';
                        });
                      },
                      validator: (value) =>
                          value == null ? 'Wali kelas wajib dipilih' : null,
                    ),
                    TextField(
                      controller: phoneController,
                      decoration:
                          const InputDecoration(labelText: 'No. HP Wali Kelas'),
                      keyboardType: TextInputType.phone,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                    child: const Text('Batal'),
                    onPressed: () => Navigator.of(context).pop()),
                ElevatedButton(
                  // --- PERUBAHAN: Teks tombol dinamis ---
                  child: Text(classDoc == null ? 'Simpan' : 'Perbarui'),
                  // --- AKHIR PERUBAHAN ---
                  onPressed: () async {
                    if (selectedTeacher == null) {
                      _showResultDialog(
                        title: 'Input Tidak Valid',
                        message: 'Wali kelas wajib dipilih!',
                      );
                      return;
                    }
                    if (classNameController.text.isEmpty ||
                        gradeLevelController.text.isEmpty) {
                      _showResultDialog(
                        title: 'Input Tidak Valid',
                        message: 'Nama Kelas dan Tingkat wajib diisi!',
                      );
                      return;
                    }

                    try {
                      // --- PERUBAHAN: Logika Simpan/Perbarui ---
                      final dataToSave = {
                        'className': classNameController.text,
                        'gradeLevel': gradeLevelController.text,
                        'homeroomTeacherRef': selectedTeacher!.reference,
                        'homeroomTeacherPhone': phoneController.text,
                      };
                      
                      String successMessage;

                      if (classDoc == null) {
                        // Mode Tambah
                        await _firestore.collection('classes').add(dataToSave);
                        successMessage = 'Kelas baru berhasil ditambahkan.';
                      } else {
                        // Mode Edit
                        await _firestore
                            .collection('classes')
                            .doc(classDoc.id)
                            .update(dataToSave);
                        successMessage = 'Data kelas berhasil diperbarui.';
                      }
                      // --- AKHIR PERUBAHAN ---

                      if (mounted) {
                        Navigator.of(context).pop();
                        _showResultDialog(
                          title: 'Berhasil',
                          message: successMessage,
                          isSuccess: true,
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        _showResultDialog(
                          title: 'Gagal',
                          message: 'Gagal menyimpan data kelas: $e',
                        );
                      }
                    }
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  // --- FUNGSI BARU: Hapus Kelas ---
  Future<void> _deleteClass(DocumentSnapshot classDoc) async {
    final className = (classDoc.data() as Map<String, dynamic>?)?['className'] ?? 'Kelas ini';

    // 1. Tampilkan Dialog Konfirmasi
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Kelas?'),
        content: Text(
            'Anda yakin ingin menghapus "$className"?\n\nPERINGATAN: Siswa yang saat ini berada di kelas ini akan kehilangan referensi kelasnya. Pastikan Anda sudah memindahkan siswa ke kelas lain terlebih dahulu.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Batal')),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
                backgroundColor: colorError, foregroundColor: Colors.white),
            child: const Text('Ya, Hapus'),
          ),
        ],
      ),
    ) ?? false;

    if (!confirm) return; // Jika batal, hentikan

    // 2. Lanjutkan penghapusan jika dikonfirmasi
    try {
      await _firestore.collection('classes').doc(classDoc.id).delete();
      if (mounted) {
        _showResultDialog(
          title: 'Berhasil',
          message: '"$className" berhasil dihapus.',
          isSuccess: true,
        );
      }
    } catch (e) {
      if (mounted) {
        _showResultDialog(
          title: 'Gagal',
          message: 'Gagal menghapus kelas: $e',
        );
      }
    }
  }
  // --- AKHIR FUNGSI BARU ---


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('Manajemen Master Kelas',
            style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoadingTeachers
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder(
              stream:
                  _firestore.collection('classes').orderBy('className').snapshots(),
              builder: (context, AsyncSnapshot<QuerySnapshot> classSnapshot) {
                if (classSnapshot.connectionState == ConnectionState.waiting &&
                    !_isLoadingTeachers) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (classSnapshot.hasError) {
                  return Center(
                      child: Text(
                          'Error memuat data kelas: ${classSnapshot.error}'));
                }
                if (!classSnapshot.hasData ||
                    classSnapshot.data!.docs.isEmpty) {
                  return const Center(child: Text('Tidak ada data kelas.'));
                }

                return ListView.builder(
                  padding:
                      const EdgeInsets.only(bottom: 100.0), // Padding bawah
                  itemCount: classSnapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    final classDoc = classSnapshot.data!.docs[index];
                    final classData =
                        classDoc.data() as Map<String, dynamic>?;

                    if (classData == null) {
                      return const Card(
                          child: ListTile(
                              title: Text('Error: Data kelas tidak valid')));
                    }

                    DocumentReference? teacherRef =
                        classData['homeroomTeacherRef'] as DocumentReference?;

                    String homeroomTeacherName = 'Belum diatur';
                    if (teacherRef != null && _teachers.isNotEmpty) {
                      try {
                        var teacher = _teachers.firstWhere(
                          (t) => t.reference == teacherRef,
                        );
                        homeroomTeacherName =
                            (teacher.data() as Map<String, dynamic>?)?['name'] ??
                                'Nama?';
                      } catch (e) {
                        print(
                            "Error finding teacher for class ${classData['className']}: $e");
                        homeroomTeacherName = 'Ref Guru Error';
                      }
                    } else if (teacherRef != null && _teachers.isEmpty) {
                      homeroomTeacherName = 'Memuat Guru...';
                    }

                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        leading: const Icon(Icons.class_,
                            color: colorPrimary, size: 40),
                        title: Text(classData['className'] ?? 'Nama Kelas?',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold)),
                        subtitle: Text(
                            "Tingkat: ${classData['gradeLevel'] ?? '?'}\nWali: $homeroomTeacherName"),
                        isThreeLine: true,
                        // --- PERUBAHAN: Menambahkan Tombol Hapus ---
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: colorAccent),
                              tooltip: 'Edit Kelas',
                              onPressed: _isLoadingTeachers
                                  ? null
                                  : () => _showFormDialog(classDoc),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  color: colorError),
                              tooltip: 'Hapus Kelas',
                              onPressed: () => _deleteClass(classDoc),
                            ),
                          ],
                        ),
                        // --- AKHIR PERUBAHAN ---
                      ),
                    );
                  },
                );
              },
            ),
      // --- PERUBAHAN: Menambahkan FAB ---
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showFormDialog(), // Panggil tanpa argumen
        backgroundColor: colorPrimary,
        tooltip: 'Tambah Kelas Baru',
        child: const Icon(Icons.add, color: Colors.white),
      ),
      // --- AKHIR PERUBAHAN ---
    );
  }
}