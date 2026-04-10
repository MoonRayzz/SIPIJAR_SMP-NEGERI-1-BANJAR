// File: lib/frontend/crud/master_data/promote_students_page.dart
// Halaman BARU untuk memindahkan siswa antar kelas (Promosi/Naik Kelas)
// VERSI 1.2: Mengganti SnackBar dengan AlertDialog (Pop-up)

// ignore_for_file: avoid_print, deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart'; // Pastikan path benar

class PromoteStudentsPage extends StatefulWidget {
  const PromoteStudentsPage({super.key});

  @override
  State<PromoteStudentsPage> createState() => _PromoteStudentsPageState();
}

class _PromoteStudentsPageState extends State<PromoteStudentsPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<DocumentSnapshot> _allClasses = [];
  bool _isLoadingClasses = true;

  DocumentSnapshot? _selectedSourceClass;
  DocumentSnapshot? _selectedDestinationClass;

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

  // --- FUNGSI HELPER BARU UNTUK POP-UP ---
  Future<void> _showResultDialog({
    required String title,
    required String message,
    bool isSuccess = false, // Defaultnya bukan sukses (untuk error/validasi)
  }) async {
    // Pastikan context masih valid sebelum menampilkan dialog
    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row( // Tambahkan Icon
          children: [
            Icon(
              isSuccess ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
              color: isSuccess ? Colors.green[600] : colorError,
            ),
            const SizedBox(width: 10),
            Text(title),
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

  Future<void> _fetchClasses() async {
    setState(() => _isLoadingClasses = true);
    try {
      var classSnapshot = await _firestore.collection('classes').get();
      var docs = classSnapshot.docs;

      docs.sort((a, b) {
        final dataA = a.data() as Map<String, dynamic>? ?? {};
        final dataB = b.data() as Map<String, dynamic>? ?? {};
        final gradeA = dataA['gradeLevel'] ?? '';
        final gradeB = dataB['gradeLevel'] ?? '';
        final nameA = dataA['className'] ?? '';
        final nameB = dataB['className'] ?? '';
        int gradeComparison = gradeA.compareTo(gradeB);
        if (gradeComparison != 0) return gradeComparison;
        return _compareNumericString(nameA, nameB);
      });

      if (mounted) {
        setState(() {
          _allClasses = docs;
          _isLoadingClasses = false;
        });
      }
    } catch (e) {
      print("Error fetching classes: $e");
      if (mounted) {
        setState(() => _isLoadingClasses = false);
        // --- GANTI SnackBar ---
        _showResultDialog(
          title: 'Gagal Memuat',
          message: 'Gagal memuat daftar kelas: $e',
        );
      }
    }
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
      var studentSnapshot = await _firestore
          .collection('students')
          .where('currentClassRef', isEqualTo: _selectedSourceClass!.reference)
          .orderBy('studentName')
          .get();

      if (mounted) {
        setState(() {
          _studentsInSourceClass = studentSnapshot.docs;
          _isLoadingStudents = false;
        });
      }
    } catch (e) {
      print("Error fetching students in class: $e");
      if (mounted) {
        setState(() => _isLoadingStudents = false);
         // --- GANTI SnackBar ---
        _showResultDialog(
          title: 'Gagal Memuat',
          message: 'Gagal memuat daftar siswa: $e',
        );
      }
    }
  }

  Future<void> _promoteSelectedStudents() async {
    // Validasi
    if (_selectedDestinationClass == null) {
       // --- GANTI SnackBar ---
       _showResultDialog(title: 'Input Tidak Lengkap', message: 'Pilih Kelas Tujuan terlebih dahulu!');
      return;
    }
    if (_selectedStudents.isEmpty) {
      // --- GANTI SnackBar ---
      _showResultDialog(title: 'Input Tidak Lengkap', message: 'Pilih minimal satu siswa!');
      return;
    }
     if (_selectedSourceClass?.reference == _selectedDestinationClass?.reference) {
      // --- GANTI SnackBar ---
       _showResultDialog(title: 'Kesalahan Logika', message: 'Kelas Asal dan Tujuan tidak boleh sama!');
       return;
    }

    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konfirmasi Pemindahan'),
        content: Text(
            'Anda yakin ingin memindahkan ${_selectedStudents.length} siswa terpilih ke kelas "${(_selectedDestinationClass!.data() as Map<String, dynamic>)['className']}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Batal')),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: colorPrimary),
            child: const Text('Ya, Pindahkan', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ) ?? false;

    if (!confirm) return;

    setState(() => _isPromoting = true);
    // SnackBar "Memproses..." bisa dihapus atau diganti dialog loading jika mau, tapi kita skip dulu

    try {
      final destinationClassRef = _selectedDestinationClass!.reference;
      int batchLimit = 400;
      int count = 0;
      WriteBatch batch = _firestore.batch();
      List<DocumentReference> studentsToUpdate = _selectedStudents.values.toList();

      for (int i = 0; i < studentsToUpdate.length; i++) {
        batch.update(studentsToUpdate[i], {'currentClassRef': destinationClassRef});
        count++;

        if (count == batchLimit || i == studentsToUpdate.length - 1) {
           print("Mengirim batch update ($count siswa)...");
           await batch.commit();
           if (i < studentsToUpdate.length - 1) {
              batch = _firestore.batch();
              count = 0;
              await Future.delayed(const Duration(milliseconds: 50));
           }
        }
      }

      print("Pemindahan siswa SELESAI.");
      if (mounted) {
         // --- GANTI SnackBar ---
         _showResultDialog(
            title: 'Berhasil',
            message: '${_selectedStudents.length} siswa telah dipindahkan.',
            isSuccess: true,
         );
        setState(() {
          _studentsInSourceClass = [];
          _selectedStudents.clear();
          _selectAll = false;
          _selectedSourceClass = null;
        });
      }
    } catch (e) {
      print("Error promoting students: $e");
      if (mounted) {
        // --- GANTI SnackBar ---
        _showResultDialog(
          title: 'Gagal',
          message: 'Gagal memindahkan siswa: $e',
        );
      }
    } finally {
      if (mounted) setState(() => _isPromoting = false);
    }
  }

  void _toggleStudentSelection(DocumentSnapshot studentDoc, bool? value) {
     if (value == null) return;
     setState(() {
        if (value) {
           _selectedStudents[studentDoc.id] = studentDoc.reference;
        } else {
           _selectedStudents.remove(studentDoc.id);
        }
         _selectAll = _selectedStudents.length == _studentsInSourceClass.length && _studentsInSourceClass.isNotEmpty;
     });
  }

  void _toggleSelectAll(bool? value) {
     if (value == null) return;
     setState(() {
       _selectAll = value;
       _selectedStudents.clear();
       if (_selectAll) {
         for (var student in _studentsInSourceClass) {
            _selectedStudents[student.id] = student.reference;
         }
       }
     });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('Promosi / Pindah Kelas Siswa',
            style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoadingClasses
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<DocumentSnapshot>(
                          value: _selectedSourceClass,
                          hint: const Text('Pilih Kelas Asal'),
                          isExpanded: true,
                          items: _allClasses.map((doc) {
                            final className = (doc.data() as Map<String, dynamic>?)?['className'] ?? 'Error';
                            return DropdownMenuItem<DocumentSnapshot>(
                              value: doc,
                              child: Text(className, overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          onChanged: (value) {
                            if(value != null && value.reference == _selectedDestinationClass?.reference){
                               setState(() => _selectedDestinationClass = null);
                            }
                            setState(() { _selectedSourceClass = value; });
                            if (value != null) {
                              _fetchStudentsInSourceClass();
                            } else {
                               setState(() {
                                 _studentsInSourceClass = [];
                                 _selectedStudents.clear();
                                 _selectAll = false;
                               });
                            }
                          },
                          decoration: InputDecoration(
                             border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                             contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15)
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8.0),
                        child: Icon(Icons.arrow_forward_rounded, color: colorAccent),
                      ),
                      Expanded(
                        child: DropdownButtonFormField<DocumentSnapshot>(
                          value: _selectedDestinationClass,
                          hint: const Text('Pilih Kelas Tujuan'),
                          isExpanded: true,
                          items: _allClasses.map((doc) {
                            final className = (doc.data() as Map<String, dynamic>?)?['className'] ?? 'Error';
                            final bool isSameAsSource = doc.reference == _selectedSourceClass?.reference;
                            return DropdownMenuItem<DocumentSnapshot>(
                              value: doc,
                              enabled: !isSameAsSource,
                              child: Text(
                                 className,
                                 overflow: TextOverflow.ellipsis,
                                 style: TextStyle( color: isSameAsSource ? Colors.grey : null),
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedDestinationClass = value;
                            });
                          },
                           decoration: InputDecoration(
                             border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                             contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15)
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(),

                  if (_selectedSourceClass != null) ...[
                     if (_studentsInSourceClass.isNotEmpty)
                       Padding(
                         padding: const EdgeInsets.symmetric(vertical: 8.0),
                         child: CheckboxListTile(
                            title: Text("Pilih Semua Siswa (${_studentsInSourceClass.length})", style: TextStyle(fontWeight: FontWeight.bold)),
                            value: _selectAll,
                            onChanged: _toggleSelectAll,
                            controlAffinity: ListTileControlAffinity.leading,
                            dense: true,
                         ),
                       ),

                    Expanded(
                      child: _isLoadingStudents
                          ? const Center(child: CircularProgressIndicator())
                          : _studentsInSourceClass.isEmpty
                            ? const Center(child: Text('Tidak ada siswa di kelas ini.'))
                            : ListView.builder(
                                padding: const EdgeInsets.only(bottom: 10.0), // Padding bawah list siswa
                                itemCount: _studentsInSourceClass.length,
                                itemBuilder: (context, index) {
                                  final studentDoc = _studentsInSourceClass[index];
                                  final studentData = studentDoc.data() as Map<String, dynamic>?;
                                  final studentName = studentData?['studentName'] ?? 'Nama?';
                                  final isSelected = _selectedStudents.containsKey(studentDoc.id);

                                  return CheckboxListTile(
                                    title: Text(studentName),
                                    value: isSelected,
                                    onChanged: (value) => _toggleStudentSelection(studentDoc, value),
                                    controlAffinity: ListTileControlAffinity.leading,
                                    dense: true,
                                  );
                                },
                              ),
                    ),
                     const SizedBox(height: 16),
                     _isPromoting
                     ? const Center(child: CircularProgressIndicator())
                     : ElevatedButton.icon(
                        icon: const Icon(Icons.move_up_rounded, color: Colors.white),
                        label: Text('Pindahkan ${_selectedStudents.length} Siswa Terpilih', style: const TextStyle(color: Colors.white)),
                        style: ElevatedButton.styleFrom(
                           backgroundColor: colorPrimary,
                           padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _selectedStudents.isEmpty || _selectedDestinationClass == null
                                   ? null
                                   : _promoteSelectedStudents,
                     )
                  ] else ... [
                     const Expanded(
                        child: Center(child: Text('Silakan pilih Kelas Asal untuk menampilkan daftar siswa.'))
                     )
                  ]
                ],
              ),
            ),
    );
  }

  // Fungsi helper sorting (tidak berubah)
  int _compareNumericString(String a, String b) {
    RegExp regex = RegExp(r'(\d+)');
    var aMatch = regex.firstMatch(a);
    var bMatch = regex.firstMatch(b);

    if (aMatch != null && bMatch != null) {
      String aTextPart = a.substring(0, aMatch.start);
      String bTextPart = b.substring(0, bMatch.start);
      int aNumPart = int.tryParse(aMatch.group(0)!) ?? 0;
      int bNumPart = int.tryParse(bMatch.group(0)!) ?? 0;
      int textComparison = aTextPart.compareTo(bTextPart);
      if (textComparison != 0) return textComparison;
      return aNumPart.compareTo(bNumPart);
    }
    return a.compareTo(b);
  }
}