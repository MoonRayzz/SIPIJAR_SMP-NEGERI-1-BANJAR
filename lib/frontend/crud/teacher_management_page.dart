// File: lib/frontend/crud/teacher_management_page.dart
// VERSI 2.1 (REFACTOR) - Mengganti SnackBar dengan AlertDialog (Pop-up)

// ignore_for_file: use_build_context_synchronously

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart'; // Pastikan path benar

class TeacherManagementPage extends StatefulWidget {
  const TeacherManagementPage({super.key});

  @override
  State<TeacherManagementPage> createState() => _TeacherManagementPageState();
}

class _TeacherManagementPageState extends State<TeacherManagementPage> {
  final CollectionReference _teachersCollection =
      FirebaseFirestore.instance.collection('teachers');

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _nipController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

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


  Future<void> _addTeacher() async {
    if (_nameController.text.isNotEmpty && _nipController.text.isNotEmpty) {
      await _teachersCollection.add({
        "name": _nameController.text,
        "nip_nipppk": _nipController.text,
        "phone": _phoneController.text
      });
      _nameController.clear();
      _nipController.clear();
      _phoneController.clear();
      Navigator.of(context).pop(); // Tutup dialog form dulu
      // --- GANTI SnackBar ---
      _showResultDialog(
          title: 'Berhasil',
          message: 'Data guru berhasil ditambahkan',
          isSuccess: true);
    } else {
      // --- GANTI SnackBar ---
      _showResultDialog(
          title: 'Input Tidak Lengkap',
          message: 'Nama dan NIP/NIPPPK wajib diisi!');
    }
  }


  Future<void> _updateTeacher(String docId) async {
    if (_nameController.text.isNotEmpty && _nipController.text.isNotEmpty) {
      await _teachersCollection.doc(docId).update({
        "name": _nameController.text,
        "nip_nipppk": _nipController.text,
        "phone": _phoneController.text
      });
      _nameController.clear();
      _nipController.clear();
      _phoneController.clear();
      Navigator.of(context).pop(); // Tutup dialog form dulu
      // --- GANTI SnackBar ---
      _showResultDialog(
          title: 'Berhasil',
          message: 'Data guru berhasil diperbarui',
          isSuccess: true);
    } else {
      // --- GANTI SnackBar ---
       _showResultDialog(
          title: 'Input Tidak Lengkap',
          message: 'Nama dan NIP/NIPPPK wajib diisi!');
    }
  }


  Future<void> _deleteTeacher(String docId) async {
     // Tambahkan konfirmasi sebelum hapus
     bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Guru?'),
        content: const Text('Anda yakin ingin menghapus data guru ini? Tindakan ini mungkin memengaruhi data laporan lama jika guru ini pernah melapor.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: colorError, foregroundColor: Colors.white),
            child: const Text('Hapus'),
          ),
        ],
      ),
    ) ?? false;

     if (confirm) {
        try {
           await _teachersCollection.doc(docId).delete();
           if (mounted) {
              // --- GANTI SnackBar ---
              _showResultDialog(
                 title: 'Berhasil',
                 message: 'Data guru berhasil dihapus',
                 isSuccess: true);
           }
        } catch (e) {
           if (mounted) {
               _showResultDialog(
                 title: 'Gagal',
                 message: 'Gagal menghapus data guru: $e');
           }
        }
     }
  }


  void _showFormDialog([DocumentSnapshot? documentSnapshot]) {
    String? docId;
    if (documentSnapshot != null) {
      docId = documentSnapshot.id;
      final data = documentSnapshot.data() as Map<String, dynamic>;
      _nameController.text = data['name'] ?? ''; // Handle null
      _nipController.text = data['nip_nipppk'] ?? ''; // Handle null
      _phoneController.text = data['phone'] ?? '';
    } else {
      _nameController.clear();
      _nipController.clear();
      _phoneController.clear();
    }
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(documentSnapshot == null ? 'Tambah Guru' : 'Edit Guru'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Nama Guru *')), // Tambah *
              TextField(
                  controller: _nipController,
                  decoration: const InputDecoration(labelText: 'NIP/NIPPPK *')), // Tambah *
              TextField(
                  controller: _phoneController,
                  decoration: const InputDecoration(labelText: 'No. HP (Contoh: 628...)'),
                  keyboardType: TextInputType.phone,
              ),
            ],
          ),
          actions: [
            TextButton(
                child: const Text('Batal'),
                onPressed: () => Navigator.of(context).pop()),
            ElevatedButton(
              child: Text(documentSnapshot == null ? 'Simpan' : 'Perbarui'),
              onPressed: () {
                if (docId == null) {
                  _addTeacher();
                } else {
                  _updateTeacher(docId);
                }
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title:
            const Text('Manajemen Guru', style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [],
      ),
      body: StreamBuilder(
        stream: _teachersCollection.orderBy('name').snapshots(),
        builder: (context, AsyncSnapshot<QuerySnapshot> streamSnapshot) {
          if (streamSnapshot.connectionState == ConnectionState.waiting) { // Check waiting state first
             return const Center(child: CircularProgressIndicator());
          }
          if (streamSnapshot.hasError) { // Check for errors
             return Center(child: Text('Error: ${streamSnapshot.error}'));
          }
          if (!streamSnapshot.hasData || streamSnapshot.data!.docs.isEmpty) { // Check for no data
            return const Center(child: Text('Tidak ada data guru.'));
          }

          // If data is available
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 80.0), // Add padding for FAB
            itemCount: streamSnapshot.data!.docs.length,
            itemBuilder: (context, index) {
              final DocumentSnapshot documentSnapshot =
                  streamSnapshot.data!.docs[index];
              final data = documentSnapshot.data() as Map<String, dynamic>?; // Null safe cast

              // Handle potential null data for a document
              if (data == null) {
                  return const Card(child: ListTile(title: Text('Error: Data guru tidak valid')));
              }

              final name = data['name'] ?? 'Nama?';
              final nip = data['nip_nipppk'] ?? 'NIP?';
              final phone = data['phone'] ?? 'Tidak ada No. HP';


              return Card(
                margin:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6), // Slightly reduce margin
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)), // Slightly rounder
                child: ListTile(
                  leading: const Icon(Icons.person_pin_rounded, color: colorPrimary, size: 35), // Slightly smaller icon
                  title: Text(name),
                  subtitle: Text(
                    "NIP/NIPPPK: $nip\nNo. HP: $phone"
                  ),
                  isThreeLine: true,
                  trailing: SizedBox(
                    width: 100,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end, // Align buttons to end
                      children: [
                        IconButton(
                            icon: const Icon(Icons.edit_note_rounded, color: colorAccent), // Different edit icon
                            tooltip: 'Edit Guru', // Added tooltip
                            onPressed: () =>
                                _showFormDialog(documentSnapshot)),
                        IconButton(
                            icon: const Icon(Icons.delete_sweep_rounded, color: colorError), // Different delete icon
                            tooltip: 'Hapus Guru', // Added tooltip
                            onPressed: () =>
                                _deleteTeacher(documentSnapshot.id)),
                      ],
                    ),
                  ),
                ),
              );
            },
          );

        },
      ),
      floatingActionButton: FloatingActionButton(
          onPressed: () => _showFormDialog(),
          backgroundColor: colorPrimary,
          tooltip: 'Tambah Guru Baru', // Added tooltip
          child: const Icon(Icons.add, color: Colors.white)),
    );
  }
}