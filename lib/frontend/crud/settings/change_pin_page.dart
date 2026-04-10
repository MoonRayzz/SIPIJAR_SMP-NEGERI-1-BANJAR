// File: lib/frontend/crud/settings/change_pin_page.dart
// Halaman BARU untuk mengganti PIN Manajemen

// ignore_for_file: deprecated_member_use, use_build_context_synchronously, avoid_print

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:pinput/pinput.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart'; // Pastikan path benar

class ChangePinPage extends StatefulWidget {
  const ChangePinPage({super.key});

  @override
  State<ChangePinPage> createState() => _ChangePinPageState();
}

class _ChangePinPageState extends State<ChangePinPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Controllers for PIN fields
  final TextEditingController _oldPinController = TextEditingController();
  final TextEditingController _newPinController = TextEditingController();
  final TextEditingController _confirmPinController = TextEditingController();

  // Focus Nodes
  final FocusNode _oldPinFocus = FocusNode();
  final FocusNode _newPinFocus = FocusNode();
  final FocusNode _confirmPinFocus = FocusNode();

  bool _isSaving = false; // Loading state

  // PinTheme (bisa disamakan dengan di home_page)
  final defaultPinTheme = PinTheme(
    width: 50, // Sedikit lebih kecil
    height: 55,
    textStyle: const TextStyle(fontSize: 20, color: Colors.black),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: colorAccent.withOpacity(0.5)), // Border lebih soft
    ),
  );

  @override
  void dispose() {
    _oldPinController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    _oldPinFocus.dispose();
    _newPinFocus.dispose();
    _confirmPinFocus.dispose();
    super.dispose();
  }

  // Fungsi hash PIN (sama seperti di home_page)
  String hashPin(String pin) {
    final bytes = utf8.encode(pin);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // Fungsi pop-up hasil (sama seperti di home_page)
  Future<void> _showResultDialog(String title, String message, {bool isSuccess = false}) async {
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
          backgroundColor: colorBackground,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row( /* ... Icon + Title ... */ ),
          content: Text(message),
          actions: [ TextButton( onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'), ) ],
      ),
    );
  }

  // Fungsi utama untuk mengganti PIN
  Future<void> _changePin() async {
    // 1. Validasi Form
    if (!_formKey.currentState!.validate()) {
      _showResultDialog('Input Tidak Valid', 'Harap periksa kembali semua isian PIN.');
      return;
    }

    // 2. Validasi PIN Baru & Konfirmasi Cocok
    final String newPin = _newPinController.text;
    final String confirmPin = _confirmPinController.text;
    if (newPin != confirmPin) {
      _showResultDialog('PIN Tidak Cocok', 'PIN Baru dan Konfirmasi PIN Baru harus sama.');
      _confirmPinController.clear(); // Kosongkan konfirmasi
      _confirmPinFocus.requestFocus(); // Fokus ke konfirmasi
      return;
    }

    // 3. Verifikasi PIN Lama
    setState(() => _isSaving = true);
    final String oldPin = _oldPinController.text;
    final String oldPinHash = hashPin(oldPin);

    try {
      final docRef = _firestore.collection('app_config').doc('settings');
      final doc = await docRef.get();
      final currentHash = doc.data()?['managementPinHash'];

      if (currentHash == null) {
         if(mounted) await _showResultDialog('Error', 'PIN saat ini belum diset di Firestore.');
         setState(() => _isSaving = false);
         return;
      }

      if (currentHash != oldPinHash) {
         if(mounted) await _showResultDialog('PIN Lama Salah', 'PIN Lama yang Anda masukkan tidak sesuai.');
         _oldPinController.clear(); // Kosongkan PIN lama
         _oldPinFocus.requestFocus(); // Fokus ke PIN lama
         setState(() => _isSaving = false);
         return;
      }

      // 4. Jika PIN Lama benar, update ke PIN Baru
      final String newPinHash = hashPin(newPin);
      await docRef.update({'managementPinHash': newPinHash});

      if (mounted) {
         await _showResultDialog('Berhasil', 'PIN Keamanan berhasil diperbarui.', isSuccess: true);
         Navigator.of(context).pop(); // Kembali ke halaman manajemen
      }

    } catch (e) {
      print("Error changing PIN: $e");
       if(mounted) await _showResultDialog('Error', 'Gagal mengganti PIN: $e');
    } finally {
       if (mounted) setState(() => _isSaving = false);
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('Ganti PIN Keamanan', style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white), // Tombol back putih
      ),
      body: SingleChildScrollView( // Agar bisa di-scroll jika keyboard muncul
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Masukkan PIN Lama dan PIN Baru Anda.',
                style: TextStyle(fontSize: 16, color: Colors.black54),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),

              // Input PIN Lama
              Text('PIN Lama (6 Digit)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700])),
              const SizedBox(height: 8),
              Pinput(
                controller: _oldPinController,
                focusNode: _oldPinFocus,
                length: 6,
                obscureText: true,
                obscuringCharacter: '●',
                defaultPinTheme: defaultPinTheme,
                focusedPinTheme: defaultPinTheme.copyWith(
                  decoration: defaultPinTheme.decoration!.copyWith(
                    border: Border.all(color: colorPrimary, width: 2),
                  ),
                ),
                validator: (value) => (value?.length ?? 0) < 6 ? 'PIN Lama harus 6 digit' : null,
                keyboardType: TextInputType.number,
                 onCompleted: (_) => _newPinFocus.requestFocus(), // Pindah fokus ke PIN baru
              ),
              const SizedBox(height: 24),

              // Input PIN Baru
              Text('PIN Baru (6 Digit)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700])),
              const SizedBox(height: 8),
              Pinput(
                controller: _newPinController,
                focusNode: _newPinFocus,
                length: 6,
                obscureText: true,
                obscuringCharacter: '●',
                defaultPinTheme: defaultPinTheme,
                focusedPinTheme: defaultPinTheme.copyWith(
                  decoration: defaultPinTheme.decoration!.copyWith(
                    border: Border.all(color: colorPrimary, width: 2),
                  ),
                ),
                 validator: (value) => (value?.length ?? 0) < 6 ? 'PIN Baru harus 6 digit' : null,
                 keyboardType: TextInputType.number,
                 onCompleted: (_) => _confirmPinFocus.requestFocus(), // Pindah fokus ke konfirmasi
              ),
              const SizedBox(height: 24),

              // Input Konfirmasi PIN Baru
              Text('Konfirmasi PIN Baru', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700])),
              const SizedBox(height: 8),
              Pinput(
                controller: _confirmPinController,
                focusNode: _confirmPinFocus,
                length: 6,
                obscureText: true,
                obscuringCharacter: '●',
                defaultPinTheme: defaultPinTheme,
                 focusedPinTheme: defaultPinTheme.copyWith(
                  decoration: defaultPinTheme.decoration!.copyWith(
                    border: Border.all(color: colorPrimary, width: 2),
                  ),
                ),
                validator: (value) {
                   if ((value?.length ?? 0) < 6) return 'Konfirmasi harus 6 digit';
                   if (value != _newPinController.text) return 'PIN tidak cocok'; // Validasi cocok
                   return null;
                },
                keyboardType: TextInputType.number,
                // onCompleted: (_) => _changePin(), // Bisa langsung simpan jika mau
              ),
              const SizedBox(height: 40),

              // Tombol Simpan
              _isSaving
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton.icon(
                      icon: const Icon(Icons.save_rounded, color: Colors.white),
                      label: const Text('Simpan Perubahan', style: TextStyle(color: Colors.white, fontSize: 16)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colorPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _changePin,
                    ),
            ],
          ),
        ),
      ),
    );
  }

   // --- Salin ulang _showResultDialog dari V2.7 ---
   // Future<void> _showResultDialog(...) async { ... }
}