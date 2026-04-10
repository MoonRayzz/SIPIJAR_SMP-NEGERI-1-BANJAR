// File: lib/web/admin/manajemen/manajemen_peraturan_page.dart
// ignore_for_file: use_build_context_synchronously, unnecessary_to_list_in_spreads

import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel; // FIX 1: Beri prefix 'excel'
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/web/app_colors.dart';
import 'package:sipijar/web/utils/skeleton_loader.dart';

class ManajemenPeraturanPage extends StatefulWidget {
  const ManajemenPeraturanPage({super.key});

  @override
  State<ManajemenPeraturanPage> createState() => _ManajemenPeraturanPageState();
}

class _ManajemenPeraturanPageState extends State<ManajemenPeraturanPage> {
  final CollectionReference _categoriesCollection = FirebaseFirestore.instance.collection('regulation_categories');
  final TextEditingController _searchController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _pointsController = TextEditingController();
  final _categoryController = TextEditingController();

  List<DocumentSnapshot> _allCategories = [];
  List<DocumentSnapshot> _filteredCategories = [];
  bool _isLoading = true;
  StreamSubscription? _subscription;

  @override
  void initState() {
    super.initState();
    _listenToRegulations();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _searchController.dispose();
    _descriptionController.dispose();
    _pointsController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  void _listenToRegulations() {
    _subscription = _categoriesCollection.orderBy('categoryName').snapshots().listen((snap) {
      if (mounted) {
        setState(() {
          _allCategories = snap.docs;
          _applyFilter();
          _isLoading = false;
        });
      }
    });
  }

  void _applyFilter() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredCategories = _allCategories.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final name = (data['categoryName'] ?? '').toString().toLowerCase();
        final List rules = data['rules'] ?? [];
        bool matchRule = rules.any((r) => r['description'].toString().toLowerCase().contains(query));
        return name.contains(query) || matchRule;
      }).toList();
    });
  }

  Future<void> _importFromExcel() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom, 
        allowedExtensions: ['xlsx'],
        withData: true
      );

      if (result != null) {
        var bytes = result.files.single.bytes;
        if (bytes == null && !kIsWeb && result.files.single.path != null) {
           bytes = File(result.files.single.path!).readAsBytesSync();
        }

        if (bytes != null) {
          // FIX 2: Gunakan excel.Excel
          var excelFile = excel.Excel.decodeBytes(bytes); 
          var sheet = excelFile.tables[excelFile.tables.keys.first];
          
          if (sheet != null) {
            Map<String, List<Map<String, dynamic>>> groupedRules = {};
            for (var i = 1; i < sheet.rows.length; i++) {
              var row = sheet.rows[i];
              if (row.length < 3) continue;

              final category = row[0]?.value?.toString().trim();
              final description = row[1]?.value?.toString().trim();
              final points = int.tryParse(row[2]?.value?.toString().trim() ?? '0');

              if (category != null && category.isNotEmpty && description != null && points != null) {
                if (!groupedRules.containsKey(category)) groupedRules[category] = [];
                groupedRules[category]!.add({'description': description, 'points': points});
              }
            }

            var batch = FirebaseFirestore.instance.batch();
            groupedRules.forEach((categoryName, rules) {
              var newRef = _categoriesCollection.doc();
              batch.set(newRef, {'categoryName': categoryName, 'rules': rules});
            });
            await batch.commit();
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("${groupedRules.length} Kategori berhasil diimpor.")));
          }
        }
      }
    } catch (e) {
      _showError("Gagal Impor: $e");
    }
  }

  Future<void> _deleteCategory(String id, String name) async {
    bool confirm = await _showConfirm("Hapus Kategori?", "Seluruh pasal dalam '$name' akan terhapus permanen.");
    if (confirm) await _categoriesCollection.doc(id).delete();
  }

  Future<void> _saveRule(String categoryId, [Map<String, dynamic>? oldRule]) async {
    if (_descriptionController.text.isEmpty || _pointsController.text.isEmpty) return;
    final newRule = {'description': _descriptionController.text.trim(), 'points': int.tryParse(_pointsController.text) ?? 0};

    if (oldRule != null) {
      await _categoriesCollection.doc(categoryId).update({'rules': FieldValue.arrayRemove([oldRule])});
    }
    await _categoriesCollection.doc(categoryId).update({'rules': FieldValue.arrayUnion([newRule])});
    Navigator.pop(context);
  }

  Future<void> _deleteRule(String categoryId, Map<String, dynamic> rule) async {
    bool confirm = await _showConfirm("Hapus Pasal?", "Pasal: ${rule['description']}");
    if (confirm) await _categoriesCollection.doc(categoryId).update({'rules': FieldValue.arrayRemove([rule])});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      body: CustomScrollView(
        slivers: [
          _buildAppBar(),
          _buildStatCards(),
          _buildSearchBar(),
          _buildRegulationList(),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 120, floating: true, pinned: true,
      backgroundColor: colorSurfaceContainerLowest, elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        centerTitle: false,
        title: const Text("Master Poin & Peraturan", style: TextStyle(color: colorOnSurface, fontWeight: FontWeight.w800, fontSize: 20)),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16, top: 12, bottom: 12),
          child: OutlinedButton.icon(
            onPressed: _importFromExcel,
            icon: const Icon(Icons.upload_file_rounded, size: 18),
            label: const Text("Import Excel"),
            style: OutlinedButton.styleFrom(side: const BorderSide(color: colorPrimary), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 32, top: 12, bottom: 12),
          child: ElevatedButton.icon(
            onPressed: _showCategoryDialog,
            icon: const Icon(Icons.create_new_folder_rounded, size: 18),
            label: const Text("Kategori Baru"),
            style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
          ),
        )
      ],
    );
  }

  Widget _buildStatCards() {
    int totalPasal = 0;
    for (var doc in _allCategories) { 
      final data = doc.data() as Map<String, dynamic>;
      totalPasal += (data['rules'] as List? ?? []).length; 
    }

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 8, 32, 24),
        child: Row(
          children: [
            _buildStatItem("Total Kategori", "${_allCategories.length}", Icons.folder_copy_rounded, colorPrimary),
            const SizedBox(width: 24),
            _buildStatItem("Total Pasal Aturan", "$totalPasal", Icons.gavel_rounded, Colors.teal),
            const SizedBox(width: 24),
            _buildStatItem("Sistem Poin", "Aktif", Icons.verified_rounded, Colors.orange),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16), border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.5))),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => _applyFilter(),
            decoration: const InputDecoration(hintText: "Cari kategori atau bunyi pasal peraturan...", prefixIcon: Icon(Icons.search_rounded, color: colorOutline), border: InputBorder.none),
          ),
        ),
      ),
    );
  }

  Widget _buildRegulationList() {
    if (_isLoading) {
      return SliverPadding(
        padding: const EdgeInsets.all(32),
        sliver: SliverList(delegate: SliverChildBuilderDelegate((ctx, i) => _buildSkeletonRow(), childCount: 3)),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.all(32),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => _buildCategoryCard(_filteredCategories[index]),
          childCount: _filteredCategories.length,
        ),
      ),
    );
  }

  Widget _buildCategoryCard(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final String name = data['categoryName'] ?? 'Tanpa Nama';
    final List rules = data['rules'] ?? [];

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(20), border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.3)), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))]),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: colorPrimary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.folder_open_rounded, color: colorPrimary)),
          title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          subtitle: Text("${rules.length} Pasal Terdaftar", style: const TextStyle(color: colorOutline, fontSize: 12)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(icon: const Icon(Icons.add_circle_outline_rounded, color: colorPrimary), onPressed: () => _showRuleDialog(doc.id), tooltip: "Tambah Pasal"),
              IconButton(icon: const Icon(Icons.delete_outline_rounded, color: colorError), onPressed: () => _deleteCategory(doc.id, name), tooltip: "Hapus Kategori"),
              const Icon(Icons.expand_more_rounded),
            ],
          ),
          children: [
            const Divider(height: 1, indent: 24, endIndent: 24),
            ...rules.map((rule) => _buildRuleTile(doc.id, rule)).toList(),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildRuleTile(String categoryId, Map<String, dynamic> rule) {
    final int pts = (rule['points'] as num? ?? 0).toInt();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: colorSurfaceContainerLow.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(rule['description'] ?? '-', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: (pts >= 50 ? colorError : colorPrimary).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                    child: Text("$pts POIN", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: pts >= 50 ? colorError : colorPrimary)),
                  ),
                ],
              ),
            ),
            IconButton(icon: const Icon(Icons.edit_outlined, size: 20, color: colorOutline), onPressed: () => _showRuleDialog(categoryId, rule)),
            IconButton(icon: const Icon(Icons.remove_circle_outline_rounded, size: 20, color: colorError), onPressed: () => _deleteRule(categoryId, rule)),
          ],
        ),
      ),
    );
  }

  void _showCategoryDialog() {
    _categoryController.clear();
    showDialog(context: context, builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text("Buat Kategori Baru"),
      content: TextField(controller: _categoryController, decoration: const InputDecoration(labelText: "Nama Kategori", border: OutlineInputBorder())),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Batal")),
        ElevatedButton(onPressed: () async {
          if (_categoryController.text.isNotEmpty) {
            await _categoriesCollection.add({'categoryName': _categoryController.text.trim(), 'rules': []});
            Navigator.pop(ctx);
          }
        }, child: const Text("Simpan")),
      ],
    ));
  }

  void _showRuleDialog(String categoryId, [Map<String, dynamic>? rule]) {
    if (rule != null) {
      _descriptionController.text = rule['description'];
      _pointsController.text = rule['points'].toString();
    } else {
      _descriptionController.clear(); _pointsController.clear();
    }
    showDialog(context: context, builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(rule == null ? "Tambah Pasal Aturan" : "Perbarui Pasal Aturan"),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: _descriptionController, maxLines: 3, decoration: const InputDecoration(labelText: "Bunyi Peraturan", border: OutlineInputBorder())),
          const SizedBox(height: 16),
          TextField(controller: _pointsController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Bobot Poin", border: OutlineInputBorder())),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Batal")),
        ElevatedButton(onPressed: () => _saveRule(categoryId, rule), child: const Text("Simpan Aturan")),
      ],
    ));
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16), border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.5))),
        child: Row(
          children: [
            Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color)),
            const SizedBox(width: 16),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: colorOutline, fontSize: 11, fontWeight: FontWeight.bold)), Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))]),
          ],
        ),
      ),
    );
  }

  Future<bool> _showConfirm(String title, String desc) async {
    return await showDialog(context: context, builder: (ctx) => AlertDialog(title: Text(title), content: Text(desc), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")), ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: colorError, foregroundColor: Colors.white), child: const Text("Hapus"))])) ?? false;
  }

  void _showError(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: colorError));

  Widget _buildSkeletonRow() {
    return Padding(padding: const EdgeInsets.only(bottom: 20), child: SkeletonUI(height: 70, borderRadius: BorderRadius.circular(20)));
  }
}