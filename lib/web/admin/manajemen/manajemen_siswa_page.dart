// File: lib/web/admin/manajemen/manajemen_siswa_page.dart
// ignore_for_file: deprecated_member_use, duplicate_ignore, use_build_context_synchronously

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';

class ManajemenSiswaPage extends StatefulWidget {
  const ManajemenSiswaPage({super.key});

  @override
  State<ManajemenSiswaPage> createState() => _ManajemenSiswaPageState();
}

class _ManajemenSiswaPageState extends State<ManajemenSiswaPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _searchController = TextEditingController();

  List<DocumentSnapshot> _students = [];
  List<DocumentSnapshot> _allClasses = [];

  // ignore: unused_field
  bool _isLoading = true;
  bool _isLoadingMore = false;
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
    _fetchInitialData();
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

  Future<void> _fetchInitialData() async {
    setState(() => _isLoading = true);
    await _fetchClasses();
    await _fetchStudents();
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _fetchClasses() async {
    try {
      var snap = await _firestore.collection('classes').orderBy('className').get();
      if (mounted) setState(() => _allClasses = snap.docs);
    } catch (_) {}
  }

  Future<void> _fetchStudents({bool isSearch = false}) async {
    if (_isLoadingMore) return;
    if (isSearch) {
      _students = [];
      _lastDocument = null;
      _hasMore = true;
      setState(() => _isLoading = true);
    } else {
      setState(() => _isLoadingMore = true);
    }

    try {
      Query query = _firestore.collection('students').orderBy('studentName').limit(_limit);

      if (_searchController.text.isNotEmpty) {
        final search = _searchController.text.toLowerCase();
        query = query.where('studentName_lowercase', isGreaterThanOrEqualTo: search)
                     .where('studentName_lowercase', isLessThanOrEqualTo: '$search\uf8ff');
      }

      if (_lastDocument != null && !isSearch) {
        query = query.startAfterDocument(_lastDocument!);
      }

      var snap = await query.get();
      if (snap.docs.length < _limit) _hasMore = false;
      if (snap.docs.isNotEmpty) _lastDocument = snap.docs.last;

      if (mounted) {
        setState(() {
          _students.addAll(snap.docs);
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _isLoading = false; _isLoadingMore = false; });
    }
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

      DocumentReference? classRef = data['currentClassRef'] as DocumentReference?;
      if (classRef != null && _allClasses.isNotEmpty) {
        try {
          _selectedClass = _allClasses.firstWhere((doc) => doc.reference == classRef);
        } catch (_) {}
      }
    } else {
      _nameController.clear();
      _nisnController.clear();
      _selectedGender = 'L';
    }

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(studentDoc == null ? 'Tambah Siswa' : 'Edit Siswa'),
              content: Container(
                constraints: const BoxConstraints(maxWidth: 400),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(controller: _nameController, decoration: const InputDecoration(labelText: 'Nama Siswa *')),
                      const SizedBox(height: 16),
                      TextField(controller: _nisnController, decoration: const InputDecoration(labelText: 'NISN')),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<DocumentSnapshot>(
                        // ignore: deprecated_member_use
                        value: _selectedClass,
                        isExpanded: true,
                        hint: const Text('Pilih Kelas *'),
                        items: _allClasses.map((doc) {
                          return DropdownMenuItem(value: doc, child: Text((doc.data() as Map)['className'] ?? '-'));
                        }).toList(),
                        onChanged: (val) => setDialogState(() => _selectedClass = val),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Text("Gender: "),
                          Radio(value: 'L', groupValue: _selectedGender, onChanged: (v) => setDialogState(() => _selectedGender = v!)),
                          const Text("L"),
                          Radio(value: 'P', groupValue: _selectedGender, onChanged: (v) => setDialogState(() => _selectedGender = v!)),
                          const Text("P"),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("Batal")),
                ElevatedButton(
                  onPressed: () async {
                    if (_nameController.text.isEmpty || _selectedClass == null) {
                      _showResultDialog(title: 'Error', message: 'Nama dan Kelas wajib diisi');
                      return;
                    }

                    final data = {
                      'studentName': _nameController.text,
                      'nisn': _nisnController.text,
                      'gender': _selectedGender,
                      'currentClassRef': _selectedClass!.reference,
                      'studentName_lowercase': _nameController.text.toLowerCase(),
                      'totalViolationPoints': (studentDoc?.data() as Map?)?['totalViolationPoints'] ?? 0,
                    };

                    try {
                      if (docId == null) {
                        await _firestore.collection('students').add(data);
                      } else {
                        await _firestore.collection('students').doc(docId).update(data);
                      }
                      if (mounted) {
                        Navigator.pop(context);
                        _showResultDialog(title: 'Berhasil', message: 'Data siswa disimpan', isSuccess: true);
                        _searchController.clear();
                        _fetchStudents(isSearch: true);
                      }
                    } catch (e) {
                      _showResultDialog(title: 'Gagal', message: '$e');
                    }
                  },
                  child: const Text("Simpan"),
                )
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteStudent(String docId) async {
    bool confirm = await showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("Hapus Siswa?"),
      content: const Text("Yakin ingin menghapus siswa ini secara permanen?"),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: colorError, foregroundColor: Colors.white), child: const Text("Hapus")),
      ],
    )) ?? false;

    if (confirm) {
      try {
        await _firestore.collection('students').doc(docId).delete();
        _showResultDialog(title: "Berhasil", message: "Siswa dihapus", isSuccess: true);
        _fetchStudents(isSearch: true);
      } catch (e) {
        _showResultDialog(title: "Gagal", message: "$e");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(title: const Text("Manajemen Siswa", style: TextStyle(color: Colors.white)), backgroundColor: colorPrimary, iconTheme: const IconThemeData(color: Colors.white)),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 900),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(hintText: "Cari Nama Siswa...", prefixIcon: Icon(Icons.search), border: OutlineInputBorder()),
                      onSubmitted: (_) => _fetchStudents(isSearch: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(onPressed: () => _fetchStudents(isSearch: true), style: ElevatedButton.styleFrom(backgroundColor: colorAccent, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)), child: const Icon(Icons.search)),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: (info) {
                    if (!_isLoadingMore && _hasMore && info.metrics.pixels >= info.metrics.maxScrollExtent - 200) {
                      _fetchStudents();
                      return true;
                    }
                    return false;
                  },
                  child: ListView.builder(
                    itemCount: _students.length + (_hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _students.length) return const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
                      
                      final doc = _students[index];
                      final data = doc.data() as Map<String, dynamic>;
                      
                      // Cari Nama Kelas
                      String className = "Loading...";
                      DocumentReference? ref = data['currentClassRef'] as DocumentReference?;
                      if (ref != null && _allClasses.isNotEmpty) {
                        try {
                          className = (_allClasses.firstWhere((c) => c.reference == ref).data() as Map)['className'];
                        } catch (_) { className = "Kelas Tidak Valid"; }
                      }

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ListTile(
                          leading: Icon(data['gender'] == 'P' ? Icons.female : Icons.male, color: colorPrimary),
                          title: Text(data['studentName'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text("NISN: ${data['nisn'] ?? '-'} • Kelas: $className"),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(icon: const Icon(Icons.edit, color: colorAccent), onPressed: () => _showFormDialog(doc)),
                              IconButton(icon: const Icon(Icons.delete, color: colorError), onPressed: () => _deleteStudent(doc.id)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showFormDialog(),
        backgroundColor: colorPrimary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("Tambah Siswa", style: TextStyle(color: Colors.white)),
      ),
    );
  }
}