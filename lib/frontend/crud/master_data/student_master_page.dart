// File: lib/frontend/crud/master_data/student_master_page.dart
// VERSI 3.1 (CLEANUP UI)
// 1. (V3.0) Fitur backfill poin dan update lowercase sudah ada.
// 2. (V3.1) Menghapus IconButton "Update Lowercase" dan "Hitung Ulang Poin"
//    dari AppBar. Tombol-tombol ini adalah fungsi admin sekali pakai
//    dan tidak diperlukan lagi di UI harian.

// ignore_for_file: prefer_final_fields, avoid_print, deprecated_member_use, use_build_context_synchronously

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart'; // Pastikan path ini benar

class StudentMasterPage extends StatefulWidget {
  const StudentMasterPage({super.key});

  @override
  State<StudentMasterPage> createState() => _StudentMasterPageState();
}

class _StudentMasterPageState extends State<StudentMasterPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _searchController = TextEditingController();

  List<DocumentSnapshot> _students = [];
  List<DocumentSnapshot> _allClasses = [];

  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _isUpdatingAll = false; // State untuk proses update & backfill
  bool _hasMore = true;
  DocumentSnapshot? _lastDocument;
  final int _limit = 20;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _nisnController = TextEditingController();
  String _selectedGender = 'L';
  DocumentSnapshot? _selectedClass;

  @override
  void initState() {
    super.initState();
    print("initState: Memulai _fetchInitialData");
    _fetchInitialData();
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

  Future<void> _fetchInitialData() async {
    if (!_isLoading) {
      setState(() => _isLoading = true);
    }
    print("_fetchInitialData: Memulai fetch classes...");
    await _fetchClasses();
    print("_fetchInitialData: Selesai fetch classes. Memulai fetch students...");
    await _fetchStudents();
    print("_fetchInitialData: Selesai fetch students.");
    if (mounted && _isLoading) {
      print("_fetchInitialData: Memastikan isLoading = false di akhir.");
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchClasses() async {
    try {
      var classSnapshot =
          await _firestore.collection('classes').orderBy('className').get();
      if (mounted) {
        print(
            "_fetchClasses: Berhasil mendapatkan ${classSnapshot.docs.length} kelas.");
        setState(() {
          _allClasses = classSnapshot.docs;
        });
      }
    } catch (e) {
      print("Error fetching classes: $e");
    }
  }

  Future<void> _fetchStudents({bool isSearch = false}) async {
    if ((_isLoadingMore || (_isLoading && _lastDocument != null)) && !isSearch) {
      print(
          "Fetch students skipped, already loading (isLoading: $_isLoading, isLoadingMore: $_isLoadingMore).");
      return;
    }

    print("Fetching students... isSearch: $isSearch");

    if (isSearch || _lastDocument == null) {
      if (!_isLoading) setState(() => _isLoading = true);
      if (_isLoadingMore) setState(() => _isLoadingMore = false);
    } else {
      if (!_isLoadingMore) setState(() => _isLoadingMore = true);
    }

    if (isSearch) {
      print("Resetting student list for new search.");
      _students = [];
      _lastDocument = null;
      _hasMore = true;
    }

    try {
      Query query =
          _firestore.collection('students').orderBy('studentName').limit(_limit);

      final String searchText = _searchController.text.trim();
      if (searchText.isNotEmpty) {
        final String searchLower = searchText.toLowerCase();
        print(
            'Searching for studentName_lowercase starting with: "$searchLower"');
        query = query
            .where('studentName_lowercase', isGreaterThanOrEqualTo: searchLower)
            .where('studentName_lowercase',
                isLessThanOrEqualTo: '$searchLower\uf8ff');
      } else {
        print('Fetching all students (no search text).');
      }

      if (_lastDocument != null && !isSearch) {
        print("Applying pagination starting after: ${_lastDocument!.id}");
        query = query.startAfterDocument(_lastDocument!);
      }

      var studentSnapshot = await query.get();
      print(
          'Firestore query executed. Found ${studentSnapshot.docs.length} documents.');

      if (studentSnapshot.docs.isEmpty ||
          studentSnapshot.docs.length < _limit) {
        print("No more documents to load or reached the limit.");
        _hasMore = false;
      }

      if (studentSnapshot.docs.isNotEmpty) {
        _lastDocument = studentSnapshot.docs.last;
      }

      if (mounted) {
        setState(() {
          _students.addAll(studentSnapshot.docs);
          _isLoading = false;
          _isLoadingMore = false;
          print(
              "Fetch successful. Total students now: ${_students.length}. isLoading: $_isLoading, isLoadingMore: $_isLoadingMore");
        });
      }
    } catch (e) {
      print("Error fetching students: $e");
      // --- PERUBAHAN: GANTI SnackBar ---
      if (e.toString().contains('requires an index')) {
        print(
            "ERROR: Firestore index needed. Please create the index suggested in the error message in your Firebase console.");
        if (mounted) {
          _showResultDialog(
            title: 'Pencarian Gagal',
            message:
                'Index Firestore belum dibuat. Cek Debug Console (View -> Debug Console) untuk melihat link pembuatan index yang disarankan Firestore.',
          );
        }
      } else {
        if (mounted) {
          _showResultDialog(
            title: 'Gagal Memuat',
            message: 'Gagal memuat siswa: $e',
          );
        }
      }
      // --- AKHIR PERUBAHAN ---

      if (mounted) {
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
          print(
              "Fetch failed. isLoading: $_isLoading, isLoadingMore: $_isLoadingMore");
        });
      }
    }
  }

  Future<void> _fetchMoreStudents() async {
    if (_isLoadingMore || !_hasMore || _isLoading) return;
    print("Fetching more students...");
    await _fetchStudents();
  }

  void _showFormDialog([DocumentSnapshot? studentDoc]) {
    String? docId;
    _selectedClass = null;

    if (studentDoc != null) {
      docId = studentDoc.id;
      final data = studentDoc.data() as Map<String, dynamic>;
      _nameController.text = data['studentName'];
      _nisnController.text = data['nisn'] ?? '';
      _selectedGender = data['gender'] ?? 'L';

      DocumentReference? currentClassRef =
          data['currentClassRef'] as DocumentReference?;
      if (currentClassRef != null) {
        try {
          if (_allClasses.isNotEmpty) {
            _selectedClass = _allClasses
                .firstWhere((doc) => doc.reference == currentClassRef);
          } else {
            print(
                'Daftar kelas (_allClasses) kosong, tidak bisa mencari kelas siswa.');
            _selectedClass = null;
          }
        } catch (e) {
          print('Kelas siswa tidak ditemukan di daftar master kelas: $e');
          _selectedClass = null;
        }
      }
    } else {
      _nameController.clear();
      _nisnController.clear();
      _selectedGender = 'L';
      _selectedClass = null;
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(studentDoc == null ? 'Tambah Siswa' : 'Edit Siswa'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                        controller: _nameController,
                        decoration:
                            const InputDecoration(labelText: 'Nama Siswa')),
                    TextField(
                        controller: _nisnController,
                        decoration: const InputDecoration(labelText: 'NISN')),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<DocumentSnapshot>(
                      value: _selectedClass,
                      isExpanded: true,
                      hint: const Text('Pilih Kelas Siswa *'),
                      items: _allClasses.map((DocumentSnapshot classDoc) {
                        final className = (classDoc.data()
                                as Map<String, dynamic>?)?['className'] ??
                            'Nama Kelas?';
                        return DropdownMenuItem<DocumentSnapshot>(
                          value: classDoc,
                          child: Text(className),
                        );
                      }).toList(),
                      onChanged: (DocumentSnapshot? newValue) {
                        setDialogState(() {
                          _selectedClass = newValue;
                        });
                      },
                      validator: (value) =>
                          value == null ? 'Kelas wajib dipilih' : null,
                    ),
                    const SizedBox(height: 16),
                    // --- PERBAIKAN DI BAWAH INI: Ganti Row dengan Column ---
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Gender:',
                          style: TextStyle(
                              fontSize: 16, color: Colors.black54)),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RadioListTile<String>(
                          title: const Text('Laki-laki'),
                          value: 'L',
                          groupValue: _selectedGender,
                          onChanged: (value) =>
                              setDialogState(() => _selectedGender = value!),
                          contentPadding: EdgeInsets.zero,
                        ),
                        RadioListTile<String>(
                          title: const Text('Perempuan'),
                          value: 'P',
                          groupValue: _selectedGender,
                          onChanged: (value) =>
                              setDialogState(() => _selectedGender = value!),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                    // --- AKHIR PERBAIKAN ---
                  ],
                ),
              ),
              actions: [
                TextButton(
                    child: const Text('Batal'),
                    onPressed: () => Navigator.of(context).pop()),
                ElevatedButton(
                  child: Text(studentDoc == null ? 'Simpan' : 'Perbarui'),
                  onPressed: () async {
                    // --- PERUBAHAN: GANTI SnackBar ---
                    if (_nameController.text.isEmpty) {
                      _showResultDialog(
                        title: 'Input Tidak Valid',
                        message: 'Nama siswa wajib diisi!',
                      );
                      return;
                    }
                    if (_selectedClass == null) {
                      _showResultDialog(
                        title: 'Input Tidak Valid',
                        message: 'Kelas siswa wajib dipilih!',
                      );
                      return;
                    }
                    // --- AKHIR PERUBAHAN ---

                    final data = {
                      'studentName': _nameController.text,
                      'nisn': _nisnController.text,
                      'gender': _selectedGender,
                      'currentClassRef': _selectedClass!.reference,
                      'studentName_lowercase':
                          _nameController.text.toLowerCase(),
                      'totalViolationPoints': (studentDoc?.data() as Map<String, dynamic>?)?['totalViolationPoints'] ?? 0,
                    };

                    try {
                      String message;
                      if (docId == null) {
                        await _firestore.collection('students').add(data);
                        message = 'Siswa baru berhasil ditambahkan';
                      } else {
                        await _firestore
                            .collection('students')
                            .doc(docId)
                            .update(data);
                        message = 'Data siswa berhasil diperbarui';
                      }
                      if (mounted) {
                        Navigator.of(context).pop();
                        // --- PERUBAHAN: GANTI SnackBar ---
                        _showResultDialog(
                          title: 'Berhasil',
                          message: message,
                          isSuccess: true,
                        );
                        // --- AKHIR PERUBAHAN ---
                        _searchController.clear();
                        _fetchStudents(isSearch: true); // Refresh list
                      }
                    } catch (e) {
                      if (mounted) {
                        // --- PERUBAHAN: GANTI SnackBar ---
                        _showResultDialog(
                          title: 'Gagal',
                          message: 'Gagal menyimpan data: $e',
                        );
                        // --- AKHIR PERUBAHAN ---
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

  Future<void> _deleteStudent(String docId) async {
    bool confirm = await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Hapus Siswa?'),
            content: const Text(
                'Anda yakin ingin menghapus data siswa ini secara permanen?'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Batal')),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: ElevatedButton.styleFrom(
                    backgroundColor: colorError,
                    foregroundColor: Colors.white),
                child: const Text('Hapus'),
              ),
            ],
          ),
        ) ??
        false;

    if (confirm) {
      try {
        await _firestore.collection('students').doc(docId).delete();
        if (mounted) {
          // --- PERUBAHAN: GANTI SnackBar ---
          _showResultDialog(
            title: 'Berhasil',
            message: 'Siswa berhasil dihapus.',
            isSuccess: true,
          );
          // --- AKHIR PERUBAHAN ---
          _searchController.clear();
          _fetchStudents(isSearch: true); // Refresh list
        }
      } catch (e) {
        if (mounted) {
          // --- PERUBAHAN: GANTI SnackBar ---
          _showResultDialog(
            title: 'Gagal',
            message: 'Gagal menghapus siswa: $e',
          );
          // --- AKHIR PERUBAHAN ---
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    print(
        "Build method called. isLoading: $_isLoading, _isUpdatingAll: $_isUpdatingAll, _students.isEmpty: ${_students.isEmpty}");
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('Manajemen Master Siswa',
            style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
        // --- PERUBAHAN: Menghapus tombol-tombol admin ---
        actions: [
          // Tampilkan loading jika sedang update all
          if (_isUpdatingAll)
            const Padding(
              padding: EdgeInsets.only(right: 16.0),
              child: Center(
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ))),
            ),
        ],
        // --- AKHIR PERUBAHAN ---
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8.0, 8.0, 8.0, 12.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    enabled: !_isUpdatingAll, // Disable search saat update all
                    decoration: InputDecoration(
                      hintText: 'Cari nama siswa (case-insensitive)...',
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              tooltip: 'Hapus Pencarian',
                              onPressed: _isUpdatingAll
                                  ? null
                                  : () {
                                      // Disable saat update all
                                      _searchController.clear();
                                      _fetchStudents(isSearch: true);
                                    },
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 10.0),
                    ),
                    onSubmitted: _isUpdatingAll
                        ? null
                        : (value) =>
                            _fetchStudents(isSearch: true), // Disable saat update all
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  icon: const Icon(Icons.search),
                  label: const Text('Cari'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colorAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  // Disable saat update all
                  onPressed: _isUpdatingAll
                      ? null
                      : () => _fetchStudents(isSearch: true),
                ),
              ],
            ),
          ),
        ),
      ),
      body: (_isLoading && _students.isEmpty) || _isUpdatingAll
          ? Center(
              child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(),
                if (_isUpdatingAll)
                  const Padding(
                    padding: EdgeInsets.only(top: 16.0),
                    child: Text(
                      "Sedang memproses data siswa...\nMohon tunggu.",
                      textAlign: TextAlign.center,
                    ),
                  )
              ],
            ))
          : RefreshIndicator(
              onRefresh: _isUpdatingAll
                  ? () async {}
                  : () => _fetchStudents(
                      isSearch: true), // Disable refresh saat update
              child: NotificationListener<ScrollNotification>(
                onNotification: (ScrollNotification scrollInfo) {
                  if (!_isLoadingMore &&
                      _hasMore &&
                      !_isUpdatingAll &&
                      scrollInfo.metrics.pixels >=
                          scrollInfo.metrics.maxScrollExtent - 200) {
                    _fetchMoreStudents();
                    return true;
                  }
                  return false;
                },
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 100.0),
                  itemCount:
                      _students.length + (_hasMore || _isLoadingMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == _students.length) {
                      if (_isLoadingMore) {
                        return const Center(
                            child: Padding(
                          padding: EdgeInsets.all(16.0),
                          child: CircularProgressIndicator(),
                        ));
                      } else if (!_hasMore) {
                        return const Center(
                            child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 24.0),
                          child: Text('--- Semua data sudah dimuat ---',
                              style: TextStyle(color: Colors.grey)),
                        ));
                      } else {
                        return const SizedBox.shrink();
                      }
                    }

                    if (index < _students.length) {
                      final studentDoc = _students[index];
                      final data = studentDoc.data() as Map<String, dynamic>?;

                      if (data == null) {
                        return const Card(
                            child: ListTile(
                                title: Text('Error: Data siswa tidak valid')));
                      }

                      String className = 'Kelas ?';
                      DocumentReference? classRef =
                          data['currentClassRef'] as DocumentReference?;
                      if (classRef != null && _allClasses.isNotEmpty) {
                        try {
                          var classDoc = _allClasses
                              .firstWhere((doc) => doc.reference == classRef);
                          className =
                              (classDoc.data() as Map<String, dynamic>?)?['className'] ??
                                  className;
                        } catch (e) {
                          print(
                              'Error finding class for student ${data['studentName']}: $e');
                        }
                      }

                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        child: ListTile(
                          leading: Icon(
                              data['gender'] == 'L' ? Icons.male : Icons.female,
                              color: colorPrimary,
                              size: 30),
                          title: Text(data['studentName'] ?? 'Nama ?'),
                          subtitle: Text(
                              "NISN: ${data['nisn'] ?? 'N/A'}\nKelas: $className"),
                          isThreeLine: true,
                          trailing: SizedBox(
                            width: 100,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                IconButton(
                                    icon: const Icon(Icons.edit,
                                        color: colorAccent),
                                    tooltip: 'Edit Siswa',
                                    onPressed: _isUpdatingAll
                                        ? null
                                        : () => _showFormDialog(studentDoc)),
                                IconButton(
                                    icon: const Icon(Icons.delete,
                                        color: colorError),
                                    tooltip: 'Hapus Siswa',
                                    onPressed: _isUpdatingAll
                                        ? null
                                        : () =>
                                            _deleteStudent(studentDoc.id)),
                              ],
                            ),
                          ),
                        ),
                      );
                    } else {
                      return Container();
                    }
                  },
                ),
              ),
            ),
      floatingActionButton: _isUpdatingAll
          ? null
          : FloatingActionButton(
              onPressed: () => _showFormDialog(),
              backgroundColor: colorPrimary,
              tooltip: 'Tambah Siswa Baru',
              child: const Icon(Icons.add, color: Colors.white)),
    );
  }
}