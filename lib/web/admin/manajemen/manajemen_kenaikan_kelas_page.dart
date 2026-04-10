// File: lib/web/admin/manajemen/manajemen_kenaikan_kelas_page.dart
// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';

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

  // --- HELPER POP-UP ---
  Future<void> _showResultDialog({required String title, required String message, bool isSuccess = false}) async {
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(children: [Icon(isSuccess ? Icons.check_circle : Icons.error, color: isSuccess ? Colors.green : Colors.red), const SizedBox(width: 10), Text(title)]),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
      ),
    );
  }

  Future<void> _fetchClasses() async {
    try {
      var snap = await _firestore.collection('classes').orderBy('className').get();
      if (mounted) setState(() { _allClasses = snap.docs; _isLoadingClasses = false; });
    } catch (_) {}
  }

  Future<void> _fetchStudentsInSourceClass() async {
    if (_selectedSourceClass == null) return;
    setState(() { _isLoadingStudents = true; _studentsInSourceClass = []; _selectedStudents.clear(); _selectAll = false; });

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
    if (_selectedDestinationClass == null || _selectedStudents.isEmpty) {
      _showResultDialog(title: "Info", message: "Pilih kelas tujuan dan minimal 1 siswa.");
      return;
    }

    bool confirm = await showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("Konfirmasi"),
      content: Text("Pindahkan ${_selectedStudents.length} siswa ke kelas ${(_selectedDestinationClass!.data() as Map)['className']}?"),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white), child: const Text("Ya, Pindahkan")),
      ],
    )) ?? false;

    if (!confirm) return;

    setState(() => _isPromoting = true);
    try {
      WriteBatch batch = _firestore.batch();
      int count = 0;
      final destRef = _selectedDestinationClass!.reference;

      for (var ref in _selectedStudents.values) {
        batch.update(ref, {'currentClassRef': destRef});
        count++;
        if (count >= 400) {
          await batch.commit();
          batch = _firestore.batch();
          count = 0;
        }
      }
      if (count > 0) await batch.commit();

      if (mounted) {
        _showResultDialog(title: "Berhasil", message: "Siswa berhasil dipindahkan.", isSuccess: true);
        setState(() { _studentsInSourceClass = []; _selectedStudents.clear(); _selectedSourceClass = null; });
      }
    } catch (e) {
      _showResultDialog(title: "Gagal", message: "$e");
    } finally {
      if (mounted) setState(() => _isPromoting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(title: const Text("Kenaikan Kelas / Pindah Kelas", style: TextStyle(color: Colors.white)), backgroundColor: colorPrimary, iconTheme: const IconThemeData(color: Colors.white)),
      body: _isLoadingClasses ? const Center(child: CircularProgressIndicator()) : Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // DROPDOWN SECTION
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<DocumentSnapshot>(
                        value: _selectedSourceClass,
                        decoration: const InputDecoration(labelText: "Dari Kelas", border: OutlineInputBorder()),
                        items: _allClasses.map((doc) => DropdownMenuItem(value: doc, child: Text((doc.data() as Map)['className']))).toList(),
                        onChanged: (val) {
                          setState(() => _selectedSourceClass = val);
                          _fetchStudentsInSourceClass();
                        },
                      ),
                    ),
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Icon(Icons.arrow_forward, size: 30, color: Colors.grey)),
                    Expanded(
                      child: DropdownButtonFormField<DocumentSnapshot>(
                        value: _selectedDestinationClass,
                        decoration: const InputDecoration(labelText: "Ke Kelas", border: OutlineInputBorder()),
                        items: _allClasses.map((doc) => DropdownMenuItem(value: doc, enabled: doc != _selectedSourceClass, child: Text((doc.data() as Map)['className']))).toList(),
                        onChanged: (val) => setState(() => _selectedDestinationClass = val),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // LIST SISWA
            Expanded(
              child: Card(
                elevation: 2,
                child: Column(
                  children: [
                    if (_studentsInSourceClass.isNotEmpty)
                      CheckboxListTile(
                        title: Text("Pilih Semua (${_studentsInSourceClass.length})", style: const TextStyle(fontWeight: FontWeight.bold)),
                        value: _selectAll,
                        onChanged: _toggleSelectAll,
                      ),
                    const Divider(height: 1),
                    Expanded(
                      child: _isLoadingStudents 
                        ? const Center(child: CircularProgressIndicator())
                        : _studentsInSourceClass.isEmpty 
                          ? const Center(child: Text("Pilih 'Dari Kelas' terlebih dahulu.")) 
                          : ListView.builder(
                              itemCount: _studentsInSourceClass.length,
                              itemBuilder: (context, index) {
                                final doc = _studentsInSourceClass[index];
                                final data = doc.data() as Map;
                                return CheckboxListTile(
                                  title: Text(data['studentName'] ?? '-'),
                                  subtitle: Text(data['nisn'] ?? '-'),
                                  value: _selectedStudents.containsKey(doc.id),
                                  onChanged: (val) {
                                    setState(() {
                                      if (val == true) _selectedStudents[doc.id] = doc.reference;
                                      else _selectedStudents.remove(doc.id);
                                      _selectAll = _selectedStudents.length == _studentsInSourceClass.length;
                                    });
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // ACTION BUTTON
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _isPromoting ? null : _promoteSelectedStudents,
                style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white),
                icon: _isPromoting ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white)) : const Icon(Icons.move_up),
                label: Text(_isPromoting ? "Memproses..." : "PINDAHKAN ${_selectedStudents.length} SISWA"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}