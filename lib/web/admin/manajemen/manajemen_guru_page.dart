// File: lib/web/admin/manajemen/manajemen_guru_page.dart
// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';

class ManajemenGuruPage extends StatefulWidget {
  const ManajemenGuruPage({super.key});

  @override
  State<ManajemenGuruPage> createState() => _ManajemenGuruPageState();
}

class _ManajemenGuruPageState extends State<ManajemenGuruPage> {
  final CollectionReference _teachersCollection =
      FirebaseFirestore.instance.collection('teachers');

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _nipController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  // --- HELPER POP-UP ---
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
      if (mounted) Navigator.of(context).pop();
      _showResultDialog(title: 'Berhasil', message: 'Data guru berhasil ditambahkan', isSuccess: true);
    } else {
      _showResultDialog(title: 'Input Tidak Lengkap', message: 'Nama dan NIP/NIPPPK wajib diisi!');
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
      if (mounted) Navigator.of(context).pop();
      _showResultDialog(title: 'Berhasil', message: 'Data guru berhasil diperbarui', isSuccess: true);
    } else {
      _showResultDialog(title: 'Input Tidak Lengkap', message: 'Nama dan NIP/NIPPPK wajib diisi!');
    }
  }

  Future<void> _deleteTeacher(String docId) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Guru?'),
        content: const Text('Anda yakin ingin menghapus data guru ini? Tindakan ini mungkin memengaruhi data laporan lama.'),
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
        if (mounted) _showResultDialog(title: 'Berhasil', message: 'Data guru berhasil dihapus', isSuccess: true);
      } catch (e) {
        if (mounted) _showResultDialog(title: 'Gagal', message: 'Gagal menghapus data guru: $e');
      }
    }
  }

  void _showFormDialog([DocumentSnapshot? documentSnapshot]) {
    String? docId;
    if (documentSnapshot != null) {
      docId = documentSnapshot.id;
      final data = documentSnapshot.data() as Map<String, dynamic>;
      _nameController.text = data['name'] ?? '';
      _nipController.text = data['nip_nipppk'] ?? '';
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
          content: Container(
            constraints: const BoxConstraints(maxWidth: 400), // Batasi lebar form di web
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: _nameController, decoration: const InputDecoration(labelText: 'Nama Guru *')),
                const SizedBox(height: 16),
                TextField(controller: _nipController, decoration: const InputDecoration(labelText: 'NIP/NIPPPK *')),
                const SizedBox(height: 16),
                TextField(controller: _phoneController, decoration: const InputDecoration(labelText: 'No. HP'), keyboardType: TextInputType.phone),
              ],
            ),
          ),
          actions: [
            TextButton(child: const Text('Batal'), onPressed: () => Navigator.of(context).pop()),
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
        title: const Text('Manajemen Guru', style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 900), // Agar list tidak terlalu lebar
          padding: const EdgeInsets.all(16),
          child: StreamBuilder(
            stream: _teachersCollection.orderBy('name').snapshots(),
            builder: (context, AsyncSnapshot<QuerySnapshot> streamSnapshot) {
              if (streamSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!streamSnapshot.hasData || streamSnapshot.data!.docs.isEmpty) {
                return const Center(child: Text('Tidak ada data guru.'));
              }

              return ListView.builder(
                itemCount: streamSnapshot.data!.docs.length,
                itemBuilder: (context, index) {
                  final DocumentSnapshot documentSnapshot = streamSnapshot.data!.docs[index];
                  final data = documentSnapshot.data() as Map<String, dynamic>?;

                  if (data == null) return const SizedBox.shrink();

                  final name = data['name'] ?? 'Nama?';
                  final nip = data['nip_nipppk'] ?? '-';
                  final phone = data['phone'] ?? '-';

                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    elevation: 2,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: colorPrimary.withOpacity(0.1),
                        child: const Icon(Icons.person, color: colorPrimary),
                      ),
                      title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text("NIP: $nip\nHP: $phone"),
                      isThreeLine: true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, color: colorAccent),
                            tooltip: 'Edit',
                            onPressed: () => _showFormDialog(documentSnapshot),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: colorError),
                            tooltip: 'Hapus',
                            onPressed: () => _deleteTeacher(documentSnapshot.id),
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
        label: const Text("Tambah Guru", style: TextStyle(color: Colors.white)),
      ),
    );
  }
}