// File: lib/web/admin/manajemen/manajemen_peraturan_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'; // Untuk kIsWeb
import 'package:flutter/material.dart';
import 'dart:io'; // Untuk File (Mobile)
import 'package:sipijar/frontend/app_colors.dart';

class ManajemenPeraturanPage extends StatefulWidget {
  const ManajemenPeraturanPage({super.key});

  @override
  State<ManajemenPeraturanPage> createState() => _ManajemenPeraturanPageState();
}

class _ManajemenPeraturanPageState extends State<ManajemenPeraturanPage> {
  final CollectionReference _categoriesCollection = FirebaseFirestore.instance.collection('regulation_categories');
  final _descriptionController = TextEditingController();
  final _pointsController = TextEditingController();
  final _categoryController = TextEditingController();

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

  // --- LOGIKA IMPOR EXCEL (WEB & MOBILE SUPPORT) ---
  Future<void> _importFromExcel() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom, 
        allowedExtensions: ['xlsx'],
        withData: true // PENTING UNTUK WEB: Agar bytes terbaca
      );

      if (result != null) {
        // Logika membaca bytes (Kompatibel Web & Mobile)
        var bytes = result.files.single.bytes;
        if (bytes == null && !kIsWeb && result.files.single.path != null) {
           // Fallback untuk Mobile jika bytes null
           bytes = File(result.files.single.path!).readAsBytesSync();
        }

        if (bytes != null) {
          var excel = Excel.decodeBytes(bytes);
          var sheet = excel.tables[excel.tables.keys.first];
          
          if (sheet != null) {
            Map<String, List<Map<String, dynamic>>> groupedRules = {};
            // Mulai loop dari baris ke-1 (indeks 1) karena baris 0 biasanya Header
            for (var i = 1; i < sheet.rows.length; i++) {
              var row = sheet.rows[i];
              // Pastikan row memiliki cukup kolom
              if (row.length < 3) continue;

              final category = row[0]?.value?.toString().trim();
              final description = row[1]?.value?.toString().trim();
              final pointsStr = row[2]?.value?.toString().trim();
              final points = int.tryParse(pointsStr ?? '0');

              if (category != null && category.isNotEmpty && description != null && points != null) {
                if (!groupedRules.containsKey(category)) groupedRules[category] = [];
                groupedRules[category]!.add({'description': description, 'points': points});
              }
            }

            // Batch Write ke Firestore
            var batch = FirebaseFirestore.instance.batch();
            groupedRules.forEach((categoryName, rules) {
              var newRef = _categoriesCollection.doc();
              batch.set(newRef, {'categoryName': categoryName, 'rules': rules});
            });
            await batch.commit();

            if (mounted) _showResultDialog(title: 'Berhasil', message: '${groupedRules.length} kategori berhasil diimpor.', isSuccess: true);
          }
        }
      }
    } catch (e) {
      if (mounted) _showResultDialog(title: 'Gagal', message: 'Error import: $e');
    }
  }

  // --- CRUD LOGIC ---
  Future<void> _addCategory() async {
    if (_categoryController.text.isNotEmpty) {
      await _categoriesCollection.add({'categoryName': _categoryController.text, 'rules': []});
      if (mounted) { Navigator.pop(context); _showResultDialog(title: "Berhasil", message: "Kategori ditambah", isSuccess: true); }
    }
  }

  Future<void> _saveRule(String categoryId, [Map<String, dynamic>? oldRule]) async {
    if (_descriptionController.text.isEmpty || _pointsController.text.isEmpty) return;
    
    final newRule = {
      'description': _descriptionController.text,
      'points': int.tryParse(_pointsController.text) ?? 0
    };

    if (oldRule != null) {
      // Update: Hapus lama, tambah baru
      await _categoriesCollection.doc(categoryId).update({'rules': FieldValue.arrayRemove([oldRule])});
    }
    await _categoriesCollection.doc(categoryId).update({'rules': FieldValue.arrayUnion([newRule])});
    
    if (mounted) { Navigator.pop(context); }
  }

  Future<void> _deleteRule(String categoryId, Map<String, dynamic> rule) async {
    bool confirm = await showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("Hapus Aturan?"),
      content: Text(rule['description']),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white), child: const Text("Hapus")),
      ],
    )) ?? false;

    if (confirm) {
      await _categoriesCollection.doc(categoryId).update({'rules': FieldValue.arrayRemove([rule])});
    }
  }

  // --- DIALOGS ---
  void _showCategoryDialog() {
    _categoryController.clear();
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("Tambah Kategori"),
      content: TextField(controller: _categoryController, decoration: const InputDecoration(labelText: "Nama Kategori")),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Batal")),
        ElevatedButton(onPressed: _addCategory, child: const Text("Simpan")),
      ],
    ));
  }

  void _showRuleDialog(String categoryId, [Map<String, dynamic>? rule]) {
    if (rule != null) {
      _descriptionController.text = rule['description'];
      _pointsController.text = rule['points'].toString();
    } else {
      _descriptionController.clear();
      _pointsController.clear();
    }
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: Text(rule == null ? "Tambah Aturan" : "Edit Aturan"),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: _descriptionController, decoration: const InputDecoration(labelText: "Deskripsi")),
          const SizedBox(height: 16),
          TextField(controller: _pointsController, decoration: const InputDecoration(labelText: "Poin"), keyboardType: TextInputType.number),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Batal")),
        ElevatedButton(onPressed: () => _saveRule(categoryId, rule), child: const Text("Simpan")),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(title: const Text("Manajemen Peraturan", style: TextStyle(color: Colors.white)), backgroundColor: colorPrimary, iconTheme: const IconThemeData(color: Colors.white), actions: [
        IconButton(icon: const Icon(Icons.upload_file), onPressed: _importFromExcel, tooltip: "Import Excel"),
      ]),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 900),
          padding: const EdgeInsets.all(16),
          child: StreamBuilder<QuerySnapshot>(
            stream: _categoriesCollection.orderBy('categoryName').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text("Belum ada peraturan."));

              return ListView.builder(
                itemCount: snapshot.data!.docs.length,
                itemBuilder: (context, index) {
                  final doc = snapshot.data!.docs[index];
                  final name = doc['categoryName'];
                  final List rules = doc['rules'] ?? [];

                  return Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    child: ExpansionTile(
                      title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      trailing: IconButton(icon: const Icon(Icons.add_circle, color: colorPrimary), onPressed: () => _showRuleDialog(doc.id)),
                      children: rules.map<Widget>((rule) {
                        return ListTile(
                          title: Text(rule['description']),
                          subtitle: Text("${rule['points']} Poin", style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(icon: const Icon(Icons.edit, color: Colors.grey), onPressed: () => _showRuleDialog(doc.id, rule)),
                              IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteRule(doc.id, rule)),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(onPressed: _showCategoryDialog, backgroundColor: colorPrimary, child: const Icon(Icons.create_new_folder, color: Colors.white)),
    );
  }
}