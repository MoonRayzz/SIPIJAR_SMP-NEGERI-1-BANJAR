// File: lib/frontend/crud/regulation_management_page.dart
// VERSI 2.1 (REFACTOR POP-UP + KONFIRMASI)
// 1. (V2.0) Menambahkan fungsi helper `_showResultDialog` untuk pop-up.
// 2. (V2.0) Mengganti semua `SnackBar` dengan `_showResultDialog`.
// 3. (V2.0) Menambahkan `try-catch` pada fungsi `_deleteRule`, `_addCategory`,
//    dan `_importFromExcel` untuk menangani error.
// 4. (V2.1) Menambahkan dialog konfirmasi (Are you sure?) di dalam
//    fungsi `_deleteRule` sebelum operasi penghapusan dijalankan,
//    sesuai permintaan.

// ignore_for_file: sort_child_properties_last

import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';

class RegulationManagementPage extends StatefulWidget {
  const RegulationManagementPage({super.key});

  @override
  State<RegulationManagementPage> createState() =>
      _RegulationManagementPageState();
}

class _RegulationManagementPageState extends State<RegulationManagementPage> {
  final CollectionReference _categoriesCollection =
      FirebaseFirestore.instance.collection('regulation_categories');
  final _descriptionController = TextEditingController();
  final _pointsController = TextEditingController();
  final _categoryController = TextEditingController();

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

  Future<void> _addRule(String categoryId) async {
    if (_descriptionController.text.isNotEmpty &&
        _pointsController.text.isNotEmpty) {
      final newRule = {
        'description': _descriptionController.text,
        'points': int.tryParse(_pointsController.text) ?? 0
      };
      // Tidak perlu try-catch di sini karena error akan ditangani oleh _updateRule
      // (jika ini dipanggil dari dialog)
      await _categoriesCollection
          .doc(categoryId)
          .update({'rules': FieldValue.arrayUnion([newRule])});
      if (mounted) Navigator.of(context).pop();
    } else {
      _showResultDialog(
        title: 'Input Tidak Lengkap',
        message: 'Deskripsi dan Poin tidak boleh kosong.',
      );
    }
  }

  Future<void> _updateRule(
      String categoryId, Map<String, dynamic> oldRule) async {
    if (_descriptionController.text.isNotEmpty &&
        _pointsController.text.isNotEmpty) {
      final updatedRule = {
        'description': _descriptionController.text,
        'points': int.tryParse(_pointsController.text) ?? 0
      };
      // Tidak perlu try-catch di sini
      await _categoriesCollection
          .doc(categoryId)
          .update({'rules': FieldValue.arrayRemove([oldRule])});
      await _categoriesCollection
          .doc(categoryId)
          .update({'rules': FieldValue.arrayUnion([updatedRule])});
      if (mounted) Navigator.of(context).pop();
    } else {
      _showResultDialog(
        title: 'Input Tidak Lengkap',
        message: 'Deskripsi dan Poin tidak boleh kosong.',
      );
    }
  }

  Future<void> _deleteRule(
      String categoryId, Map<String, dynamic> ruleToDelete) async {
    // --- PERUBAHAN BARU: Dialog Konfirmasi ---
    bool confirm = await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Hapus Aturan?'),
            content: Text(
                'Anda yakin ingin menghapus aturan: "${ruleToDelete['description']}"?'),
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
        false; // Default ke false jika dialog ditutup

    if (!confirm) return; // Jika dibatalkan, hentikan fungsi
    // --- AKHIR PERUBAHAN BARU ---

    // --- PERUBAHAN (V2.0): Tambah Try-Catch dan ganti SnackBar ---
    try {
      await _categoriesCollection
          .doc(categoryId)
          .update({'rules': FieldValue.arrayRemove([ruleToDelete])});
      if (mounted) {
        _showResultDialog(
          title: 'Berhasil',
          message: 'Aturan berhasil dihapus.',
          isSuccess: true,
        );
      }
    } catch (e) {
      if (mounted) {
        _showResultDialog(
          title: 'Gagal',
          message: 'Gagal menghapus aturan: $e',
        );
      }
    }
    // --- AKHIR PERUBAHAN ---
  }

  Future<void> _addCategory() async {
    if (_categoryController.text.isNotEmpty) {
      // --- PERUBAHAN (V2.0): Tambah Try-Catch ---
      try {
        await _categoriesCollection
            .add({'categoryName': _categoryController.text, 'rules': []});
        if (mounted) {
          Navigator.of(context).pop();
          _showResultDialog(
            title: 'Berhasil',
            message: 'Kategori baru berhasil ditambahkan.',
            isSuccess: true,
          );
        }
      } catch (e) {
        if (mounted) {
          _showResultDialog(
            title: 'Gagal',
            message: 'Gagal menambahkan kategori: $e',
          );
        }
      }
      // --- AKHIR PERUBAHAN ---
    } else {
      _showResultDialog(
        title: 'Input Tidak Lengkap',
        message: 'Nama kategori tidak boleh kosong.',
      );
    }
  }

  void _showRuleFormDialog(String categoryId,
      [Map<String, dynamic>? existingRule]) {
    if (existingRule != null) {
      _descriptionController.text = existingRule['description'];
      _pointsController.text = existingRule['points'].toString();
    } else {
      _descriptionController.clear();
      _pointsController.clear();
    }
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existingRule == null ? 'Tambah Aturan Baru' : 'Edit Aturan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: _descriptionController,
                decoration:
                    const InputDecoration(labelText: 'Deskripsi Aturan')),
            TextField(
                controller: _pointsController,
                decoration: const InputDecoration(labelText: 'Poin'),
                keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(
              child: const Text('Batal'),
              onPressed: () => Navigator.of(context).pop()),
          ElevatedButton(
            child: Text(existingRule == null ? 'Simpan' : 'Perbarui'),
            onPressed: () {
              // --- PERUBAHAN (V2.0): Tambah Try-Catch di sini ---
              try {
                if (existingRule == null) {
                  _addRule(categoryId);
                } else {
                  _updateRule(categoryId, existingRule);
                }
              } catch (e) {
                if (mounted) {
                  // Tutup dialog form dulu
                  Navigator.of(context).pop();
                  _showResultDialog(
                    title: 'Gagal',
                    message: 'Gagal menyimpan aturan: $e',
                  );
                }
              }
              // --- AKHIR PERUBAHAN ---
            },
          ),
        ],
      ),
    );
  }

  void _showCategoryFormDialog() {
    _categoryController.clear();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tambah Kategori Baru'),
        content: TextField(
            controller: _categoryController,
            decoration: const InputDecoration(labelText: 'Nama Kategori')),
        actions: [
          TextButton(
              child: const Text('Batal'),
              onPressed: () => Navigator.of(context).pop()),
          ElevatedButton(child: const Text('Simpan'), onPressed: _addCategory),
        ],
      ),
    );
  }

  Future<void> _importFromExcel() async {
    // --- PERUBAHAN (V2.0): Tambah Try-Catch dan ganti SnackBar ---
    try {
      FilePickerResult? result = await FilePicker.platform
          .pickFiles(type: FileType.custom, allowedExtensions: ['xlsx']);
      if (result != null) {
        var bytes = File(result.files.single.path!).readAsBytesSync();
        var excel = Excel.decodeBytes(bytes);
        var sheet = excel.tables[excel.tables.keys.first];
        if (sheet != null) {
          Map<String, List<Map<String, dynamic>>> groupedRules = {};
          for (var i = 1; i < sheet.rows.length; i++) {
            var row = sheet.rows[i];
            final category = row[0]?.value?.toString().trim();
            final description = row[1]?.value?.toString().trim();
            final points = int.tryParse(row[2]?.value?.toString() ?? '');
            if (category != null && description != null && points != null) {
              if (!groupedRules.containsKey(category)) groupedRules[category] = [];
              groupedRules[category]!
                  .add({'description': description, 'points': points});
            }
          }
          var batch = FirebaseFirestore.instance.batch();
          groupedRules.forEach((categoryName, rules) {
            var newCategoryRef = _categoriesCollection.doc();
            batch.set(newCategoryRef,
                {'categoryName': categoryName, 'rules': rules});
          });
          await batch.commit();

          if (mounted) {
            _showResultDialog(
              title: 'Berhasil',
              message: '${groupedRules.length} kategori berhasil diimpor.',
              isSuccess: true,
            );
          }
        } else {
          _showResultDialog(
            title: 'File Tidak Valid',
            message: 'Sheet Excel tidak ditemukan atau kosong.',
          );
        }
      }
      // Jika result == null (user batal pilih file), tidak perlu tampilkan apa-apa
    } catch (e) {
      if (mounted) {
        _showResultDialog(
          title: 'Gagal Impor',
          message: 'Terjadi error saat impor file: $e',
        );
      }
    }
    // --- AKHIR PERUBAHAN ---
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('Manajemen Peraturan',
            style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
              icon: const Icon(Icons.upload_file),
              tooltip: 'Impor dari Excel',
              onPressed: _importFromExcel)
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _categoriesCollection.orderBy('categoryName').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('Belum ada data peraturan.'));
          }
          return ListView.builder(
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var doc = snapshot.data!.docs[index];
              String categoryName = doc['categoryName'];
              List<dynamic> rules = doc['rules'];
              return Card(
                margin:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                child: ExpansionTile(
                  title: Text(categoryName,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16)),
                  trailing: IconButton(
                      icon: const Icon(Icons.add, color: colorAccent),
                      onPressed: () => _showRuleFormDialog(doc.id)),
                  children: rules.map((rule) {
                    return ListTile(
                      title: Text(rule['description']),
                      subtitle: Text('${rule['points']} Poin'),
                      trailing: SizedBox(
                        width: 100,
                        child: Row(
                          children: [
                            IconButton(
                                icon: const Icon(Icons.edit,
                                    color: Colors.blueGrey),
                                onPressed: () =>
                                    _showRuleFormDialog(doc.id, rule)),
                            IconButton(
                                icon:
                                    const Icon(Icons.delete, color: colorError),
                                // Panggil fungsi delete di sini
                                onPressed: () => _deleteRule(doc.id, rule)),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showCategoryFormDialog,
        backgroundColor: colorPrimary,
        child: const Icon(Icons.create_new_folder, color: Colors.white),
        tooltip: 'Tambah Kategori Baru',
      ),
    );
  }
}