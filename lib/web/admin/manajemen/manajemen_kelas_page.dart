// File: lib/web/admin/manajemen/manajemen_kelas_page.dart
// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';

class ManajemenKelasPage extends StatefulWidget {
  const ManajemenKelasPage({super.key});

  @override
  State<ManajemenKelasPage> createState() => _ManajemenKelasPageState();
}

class _ManajemenKelasPageState extends State<ManajemenKelasPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<DocumentSnapshot> _teachers = [];
  bool _isLoadingTeachers = true;

  @override
  void initState() {
    super.initState();
    _fetchTeachers();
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
            Expanded(child: Text(title)),
          ],
        ),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))],
      ),
    );
  }

  Future<void> _fetchTeachers() async {
    try {
      var teacherSnapshot = await _firestore.collection('teachers').orderBy('name').get();
      if (mounted) {
        setState(() {
          _teachers = teacherSnapshot.docs;
          _isLoadingTeachers = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingTeachers = false);
        _showResultDialog(title: 'Gagal', message: 'Gagal memuat data guru: $e');
      }
    }
  }

  void _showFormDialog([DocumentSnapshot? classDoc]) {
    var classData = classDoc?.data() as Map<String, dynamic>?;

    final classNameController = TextEditingController(text: classData?['className'] ?? '');
    final gradeLevelController = TextEditingController(text: classData?['gradeLevel'] ?? '');
    final phoneController = TextEditingController(text: classData?['homeroomTeacherPhone'] ?? '');

    DocumentReference? currentTeacherRef = classData?['homeroomTeacherRef'] as DocumentReference?;
    DocumentSnapshot? selectedTeacher;

    if (currentTeacherRef != null && _teachers.isNotEmpty) {
      try {
        selectedTeacher = _teachers.firstWhere((doc) => doc.reference == currentTeacherRef);
      } catch (_) {}
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(classDoc == null ? 'Tambah Kelas Baru' : 'Edit Data Kelas'),
              content: Container(
                constraints: const BoxConstraints(maxWidth: 400),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(controller: classNameController, decoration: const InputDecoration(labelText: 'Nama Kelas *')),
                      const SizedBox(height: 16),
                      TextField(controller: gradeLevelController, decoration: const InputDecoration(labelText: 'Tingkat (Contoh: VII, VIII, IX) *')),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<DocumentSnapshot>(
                        value: selectedTeacher,
                        isExpanded: true,
                        hint: const Text('Pilih Wali Kelas *'),
                        items: _teachers.map((DocumentSnapshot teacher) {
                          final teacherName = (teacher.data() as Map<String, dynamic>?)?['name'] ?? '-';
                          return DropdownMenuItem(value: teacher, child: Text(teacherName));
                        }).toList(),
                        onChanged: (DocumentSnapshot? newValue) {
                          setDialogState(() {
                            selectedTeacher = newValue;
                            phoneController.text = (newValue?.data() as Map<String, dynamic>?)?['phone'] ?? '';
                          });
                        },
                      ),
                      const SizedBox(height: 16),
                      TextField(controller: phoneController, decoration: const InputDecoration(labelText: 'No. HP Wali Kelas'), keyboardType: TextInputType.phone),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(child: const Text('Batal'), onPressed: () => Navigator.of(context).pop()),
                ElevatedButton(
                  child: Text(classDoc == null ? 'Simpan' : 'Perbarui'),
                  onPressed: () async {
                    if (selectedTeacher == null || classNameController.text.isEmpty || gradeLevelController.text.isEmpty) {
                      _showResultDialog(title: 'Input Tidak Valid', message: 'Semua field bertanda * wajib diisi.');
                      return;
                    }

                    try {
                      final dataToSave = {
                        'className': classNameController.text,
                        'gradeLevel': gradeLevelController.text,
                        'homeroomTeacherRef': selectedTeacher!.reference,
                        'homeroomTeacherPhone': phoneController.text,
                      };

                      if (classDoc == null) {
                        await _firestore.collection('classes').add(dataToSave);
                      } else {
                        await _firestore.collection('classes').doc(classDoc.id).update(dataToSave);
                      }

                      if (mounted) {
                        // ignore: use_build_context_synchronously
                        Navigator.of(context).pop();
                        _showResultDialog(title: 'Berhasil', message: 'Data kelas berhasil disimpan.', isSuccess: true);
                      }
                    } catch (e) {
                      if (mounted) _showResultDialog(title: 'Gagal', message: 'Error: $e');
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

  Future<void> _deleteClass(DocumentSnapshot classDoc) async {
    final className = (classDoc.data() as Map<String, dynamic>?)?['className'] ?? 'Kelas ini';
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Kelas?'),
        content: Text('Anda yakin ingin menghapus "$className"? Siswa di kelas ini akan kehilangan referensi kelasnya.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(context).pop(true), style: ElevatedButton.styleFrom(backgroundColor: colorError, foregroundColor: Colors.white), child: const Text('Hapus')),
        ],
      ),
    ) ?? false;

    if (confirm) {
      try {
        await _firestore.collection('classes').doc(classDoc.id).delete();
        if (mounted) _showResultDialog(title: 'Berhasil', message: 'Kelas berhasil dihapus.', isSuccess: true);
      } catch (e) {
        if (mounted) _showResultDialog(title: 'Gagal', message: 'Error: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('Manajemen Kelas', style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoadingTeachers
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 900),
                padding: const EdgeInsets.all(16),
                child: StreamBuilder(
                  stream: _firestore.collection('classes').orderBy('className').snapshots(),
                  builder: (context, AsyncSnapshot<QuerySnapshot> snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text('Tidak ada data kelas.'));

                    return GridView.builder(
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 400,
                        mainAxisExtent: 140, // Tinggi kartu
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                      ),
                      itemCount: snapshot.data!.docs.length,
                      itemBuilder: (context, index) {
                        final classDoc = snapshot.data!.docs[index];
                        final classData = classDoc.data() as Map<String, dynamic>?;
                        if (classData == null) return const SizedBox.shrink();

                        // Ambil nama wali kelas dari referensi
                        String teacherName = "Memuat...";
                        DocumentReference? tr = classData['homeroomTeacherRef'] as DocumentReference?;
                        if (tr != null && _teachers.isNotEmpty) {
                          try {
                            teacherName = (_teachers.firstWhere((t) => t.reference == tr).data() as Map<String, dynamic>)['name'] ?? '-';
                          } catch (_) { teacherName = "Error Ref"; }
                        }

                        return Card(
                          elevation: 2,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        classData['className'] ?? '-',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: colorPrimary),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(color: Colors.orange[100], borderRadius: BorderRadius.circular(8)),
                                      child: Text(classData['gradeLevel'] ?? '?', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text("Wali: $teacherName", style: TextStyle(color: Colors.grey[700]), overflow: TextOverflow.ellipsis),
                                const Spacer(),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit, color: colorAccent),
                                      onPressed: () => _showFormDialog(classDoc),
                                      tooltip: "Edit",
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete, color: colorError),
                                      onPressed: () => _deleteClass(classDoc),
                                      tooltip: "Hapus",
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showFormDialog(),
        backgroundColor: colorPrimary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("Tambah Kelas", style: TextStyle(color: Colors.white)),
      ),
    );
  }
}