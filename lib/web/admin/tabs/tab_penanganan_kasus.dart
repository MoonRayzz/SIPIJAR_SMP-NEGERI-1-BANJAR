// File: lib/web/admin/tabs/tab_penanganan_kasus.dart
// VERSI FINAL: PROTEKSI PIN + POP-UP NOTIFIKASI + FITUR DELETE/RESET KASUS

// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'package:crypto/crypto.dart'; 
import 'dart:convert'; 

class TabPenangananKasus extends StatefulWidget {
  final int initialIndex; 
  const TabPenangananKasus({super.key, this.initialIndex = 0});

  @override
  State<TabPenangananKasus> createState() => TabPenangananKasusState();
}

class TabPenangananKasusState extends State<TabPenangananKasus> with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late TabController _subTabController;
  bool _isProcessing = false;
  
  // --- LOGIKA KEAMANAN (PIN) ---
  bool _isUnlocked = false;

  void lock() {
    if (mounted) setState(() => _isUnlocked = false);
  }

  String _hashPin(String pin) {
    final bytes = utf8.encode(pin);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<void> _unlockTab() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _PinVerificationDialog(hashFunction: _hashPin),
    );

    if (result == true) {
      if (mounted) setState(() => _isUnlocked = true);
    }
  }
  // -----------------------------

  // --- HELPER POP-UP (PENGGANTI SNACKBAR) ---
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
  // ------------------------------------------

  @override
  void initState() {
    super.initState();
    _subTabController = TabController(length: 5, vsync: this, initialIndex: widget.initialIndex);
  }

  @override
  void dispose() {
    _subTabController.dispose();
    super.dispose();
  }

  // --- LOGIKA UPDATE STATUS (PROSES SP) ---
  Future<void> _updateStudentStatus(DocumentSnapshot doc, int nextLevel, String actionLabel) async {
    bool confirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Konfirmasi $actionLabel"),
        content: Text("Proses siswa ini menjadi: $actionLabel?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white),
            child: const Text("Ya, Proses"),
          ),
        ],
      ),
    ) ?? false;

    if (!confirm) return;

    setState(() => _isProcessing = true);
    try {
      await _firestore.collection('students').doc(doc.id).update({
        'processingLevel': nextLevel,
        'lastActionDate': FieldValue.serverTimestamp(), 
      });
      
      if (mounted) {
        _showResultDialog(
          title: "Berhasil", 
          message: "Status siswa berhasil diperbarui.", 
          isSuccess: true
        );
      }
    } catch (e) {
      if (mounted) _showResultDialog(title: "Gagal", message: "Terjadi kesalahan: $e");
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // --- LOGIKA HAPUS / RESET KASUS (FITUR BARU) ---
  Future<void> _resetStudentCase(DocumentSnapshot doc) async {
    bool confirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Hapus Kasus Siswa"),
        content: const Text(
          "Apakah Anda yakin ingin menghapus siswa ini dari daftar penanganan?\n\n"
          "Tindakan ini akan me-reset Poin menjadi 0 dan Level menjadi Normal. "
          "Gunakan ini jika data pelanggaran fisik sudah dihapus tetapi nama masih muncul.",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text("Ya, Hapus/Reset"),
          ),
        ],
      ),
    ) ?? false;

    if (!confirm) return;

    setState(() => _isProcessing = true);
    try {
      // Kita RESET poin dan levelnya ke 0 agar hilang dari list ini
      await _firestore.collection('students').doc(doc.id).update({
        'totalViolationPoints': 0,
        'processingLevel': 0,
        'lastActionDate': null, 
      });
      
      if (mounted) {
        _showResultDialog(
          title: "Dihapus", 
          message: "Data kasus siswa berhasil dibersihkan dari daftar ini.", 
          isSuccess: true
        );
      }
    } catch (e) {
      if (mounted) _showResultDialog(title: "Gagal", message: "Gagal menghapus: $e");
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isUnlocked) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(color: Colors.grey[200], shape: BoxShape.circle),
              child: const Icon(Icons.verified_user_rounded, size: 80, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            const Text("Akses Terbatas (BK/Kesiswaan)", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 8),
            const Text("Masukkan PIN Admin untuk melihat data kasus siswa.", style: TextStyle(fontSize: 16, color: Colors.grey)),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _unlockTab,
              icon: const Icon(Icons.lock_open, color: Colors.white),
              label: const Text("Buka Akses"),
              style: ElevatedButton.styleFrom(
                backgroundColor: colorPrimary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
                textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Pusat Penanganan Kasus", style: TextStyle(color: Colors.black87, fontSize: 18)),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: TextButton.icon(
              onPressed: lock,
              icon: const Icon(Icons.lock, size: 18, color: Colors.grey),
              label: const Text("Kunci", style: TextStyle(color: Colors.grey)),
            ),
          )
        ],
        bottom: TabBar(
          controller: _subTabController,
          labelColor: colorPrimary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: colorPrimary,
          isScrollable: true,
          tabs: const [
            Tab(text: "Perlu Tindakan"),
            Tab(text: "Status SP 1"),
            Tab(text: "Status SP 2"),
            Tab(text: "Status SP 3"),
            Tab(text: "Arsip DO/Pindah"),
          ],
        ),
      ),
      body: _isProcessing 
        ? const Center(child: CircularProgressIndicator())
        : TabBarView(
            controller: _subTabController,
            children: [
              _buildListByCondition((d, p, l) => _needsAction(p, l)),
              _buildListByLevel(1),
              _buildListByLevel(2),
              _buildListByLevel(3),
              _buildListByLevel(4),
            ],
          ),
    );
  }

  bool _needsAction(int points, int level) {
    if (level == 4) return false;
    if (points >= 61 && level < 3) return true;
    if (points >= 41 && level < 2) return true;
    if (points >= 21 && level < 1) return true;
    if (points >= 61 && level == 3) return true;
    return false;
  }

  Widget _buildListByLevel(int targetLevel) {
    return _buildListByCondition((data, points, level) => level == targetLevel);
  }

  Widget _buildListByCondition(bool Function(Map<String, dynamic>, int, int) condition) {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore.collection('students').where('totalViolationPoints', isGreaterThanOrEqualTo: 21).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        
        final docs = snapshot.data!.docs.where((d) {
          final data = d.data() as Map<String, dynamic>;
          final points = (data['totalViolationPoints'] as num?)?.toInt() ?? 0;
          final level = (data['processingLevel'] as num?)?.toInt() ?? 0;
          return condition(data, points, level);
        }).toList();

        if (docs.isEmpty) return const Center(child: Text("Tidak ada data di kategori ini.", style: TextStyle(color: Colors.grey)));

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>;
            final points = (data['totalViolationPoints'] as num?)?.toInt() ?? 0;
            final level = (data['processingLevel'] as num?)?.toInt() ?? 0;
            return _buildCard(doc, data, points, level);
          },
        );
      },
    );
  }

  Widget _buildCard(DocumentSnapshot doc, Map<String, dynamic> data, int points, int level) {
    String status = "Aman";
    Color color = Colors.grey;
    if (level == 1) { status = "SP 1"; color = Colors.blue; }
    if (level == 2) { status = "SP 2"; color = Colors.purple; }
    if (level == 3) { status = "SP 3"; color = Colors.orange; }
    if (level == 4) { status = "DO / Pindah"; color = Colors.red; }

    Widget? actionButton;
    
    // Logika Tombol Proses (Utama)
    if (_needsAction(points, level)) {
      String btnLabel = "Proses";
      int nextLvl = level + 1;
      if (points >= 61 && level == 3) {
        btnLabel = "AMBIL TINDAKAN DO";
        nextLvl = 4;
      } else if (points >= 61) {
        btnLabel = "Proses SP 3";
        nextLvl = 3;
      } else if (points >= 41) {
        btnLabel = "Proses SP 2";
        nextLvl = 2;
      } else if (points >= 21) {
        btnLabel = "Proses SP 1";
        nextLvl = 1;
      }

      actionButton = ElevatedButton(
        onPressed: () => _updateStudentStatus(doc, nextLvl, btnLabel),
        style: ElevatedButton.styleFrom(backgroundColor: nextLvl == 4 ? Colors.red : colorPrimary, foregroundColor: Colors.white),
        child: Text(btnLabel),
      );
    } else if (level == 4) {
       actionButton = const Chip(label: Text("Arsip Permanen"), backgroundColor: Colors.grey);
    } else {
       actionButton = const Chip(label: Text("Menunggu Poin"), backgroundColor: Colors.greenAccent);
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: color.withOpacity(0.1), child: Text("${data['studentName'][0]}")),
        title: Text(data['studentName'], style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text("Poin: $points  •  Status Saat Ini: $status"),
        // UPDATE: MENAMBAHKAN ROW UNTUK TOMBOL DELETE
        trailing: Row(
          mainAxisSize: MainAxisSize.min, // Agar tidak memakan semua ruang
          children: [
            // TOMBOL DELETE / RESET
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              tooltip: "Hapus/Reset Kasus Siswa Ini",
              onPressed: () => _resetStudentCase(doc),
            ),
            const SizedBox(width: 8),
            // TOMBOL PROSES (YANG LAMA)
            actionButton,
          ],
        ),
      ),
    );
  }
}

// --- DIALOG PIN ---
class _PinVerificationDialog extends StatefulWidget {
  final String Function(String) hashFunction;
  const _PinVerificationDialog({required this.hashFunction});

  @override
  State<_PinVerificationDialog> createState() => _PinVerificationDialogState();
}

class _PinVerificationDialogState extends State<_PinVerificationDialog> {
  final TextEditingController _pinController = TextEditingController();
  bool _isChecking = false;
  String? _errorMsg;

  Future<void> _checkPin() async {
    setState(() { _isChecking = true; _errorMsg = null; });
    final inputPin = _pinController.text.trim();

    try {
      final doc = await FirebaseFirestore.instance.collection('app_config').doc('settings').get();
      if (!doc.exists) throw "Konfigurasi PIN belum diatur.";
      final correctHash = doc.data()?['managementPinHash'];
      if (correctHash == null) throw "PIN belum diset di server.";

      if (widget.hashFunction(inputPin) == correctHash) {
        if (mounted) Navigator.pop(context, true);
      } else {
        setState(() => _errorMsg = "PIN Salah!");
      }
    } catch (e) {
      setState(() => _errorMsg = "Error: $e");
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(children: [Icon(Icons.lock, color: colorPrimary), SizedBox(width: 10), Text("Verifikasi BK/Kesiswaan")]),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text("Masukkan PIN Admin untuk melanjutkan."),
          const SizedBox(height: 16),
          TextField(
            controller: _pinController,
            obscureText: true,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: "••••••",
              counterText: "",
              errorText: _errorMsg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onSubmitted: (_) => _checkPin(),
            autofocus: true,
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Batal")),
        ElevatedButton(
          onPressed: _isChecking ? null : _checkPin,
          style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white),
          child: _isChecking ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text("Buka"),
        ),
      ],
    );
  }
}