// File: lib/frontend/crud/image_management_page.dart
// VERSI 2.0 (REFACTOR POP-UP)
// 1. Menambahkan fungsi helper `_showResultDialog` untuk menampilkan pop-up.
// 2. Mengganti `SnackBar` di dalam `_deleteImage` dengan `_showResultDialog` untuk notifikasi sukses.
// 3. Menambahkan blok `try-catch` di dalam `_deleteImage` untuk menangani error.
// 4. Menambahkan pemanggilan `_showResultDialog` untuk menampilkan pesan error jika gagal menghapus.

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:sipijar/frontend/app_colors.dart';

class ImageManagementPage extends StatefulWidget {
  const ImageManagementPage({super.key});
  @override
  State<ImageManagementPage> createState() => _ImageManagementPageState();
}

class _ImageManagementPageState extends State<ImageManagementPage> {
  final CollectionReference _reportsCollection =
      FirebaseFirestore.instance.collection('violation_reports');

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

  Future<void> _deleteImage(String docId) async {
    bool confirm = await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Hapus Gambar?'),
            content: const Text(
                'Anda yakin ingin menghapus gambar bukti ini dari laporan? Laporan tidak akan dihapus.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Batal')),
              ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Hapus')),
            ],
          ),
        ) ??
        false;

    if (confirm) {
      // --- PERUBAHAN DI SINI: Tambah Try-Catch dan ganti SnackBar ---
      try {
        await _reportsCollection.doc(docId).update({'photoBase64': null});

        if (mounted) {
          _showResultDialog(
            title: 'Berhasil',
            message: 'Gambar berhasil dihapus dari laporan.',
            isSuccess: true,
          );
        }
      } catch (e) {
        if (mounted) {
          _showResultDialog(
            title: 'Gagal',
            message: 'Gagal menghapus gambar: $e',
          );
        }
      }
      // --- AKHIR PERUBAHAN ---
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title:
            const Text('Manajemen Gambar', style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _reportsCollection
            .where('photoBase64', isNotEqualTo: null)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
                child: Text('Tidak ada gambar bukti yang tersimpan.'));
          }

          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
            ),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var doc = snapshot.data!.docs[index];
              String base64String = doc['photoBase64'];

              return Card(
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 4,
                child: GridTile(
                  footer: GridTileBar(
                    backgroundColor: Colors.black45,
                    title: Text(
                      doc['studentName'],
                      style: const TextStyle(fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      doc['violationDescription'],
                      style: const TextStyle(fontSize: 10),
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.white),
                      onPressed: () => _deleteImage(doc.id),
                    ),
                  ),
                  child: Image.memory(
                    base64Decode(base64String),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => const Center(
                      child: Icon(Icons.broken_image,
                          size: 50, color: Colors.grey),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}