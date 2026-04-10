// File: lib/web/admin/manajemen/manajemen_ganti_pin_page.dart
// ignore_for_file: use_build_context_synchronously

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';

class ManajemenGantiPinPage extends StatefulWidget {
  const ManajemenGantiPinPage({super.key});

  @override
  State<ManajemenGantiPinPage> createState() => _ManajemenGantiPinPageState();
}

class _ManajemenGantiPinPageState extends State<ManajemenGantiPinPage> {
  final _formKey = GlobalKey<FormState>();
  final _oldPinController = TextEditingController();
  final _newPinController = TextEditingController();
  final _confirmPinController = TextEditingController();
  bool _isSaving = false;

  String _hashPin(String pin) {
    final bytes = utf8.encode(pin);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<void> _showResultDialog(String title, String message, {bool isSuccess = false}) async {
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(children: [Icon(isSuccess ? Icons.check_circle : Icons.error, color: isSuccess ? Colors.green : Colors.red), const SizedBox(width: 10), Text(title)]),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("OK"))],
      ),
    );
  }

  Future<void> _changePin() async {
    if (!_formKey.currentState!.validate()) return;

    if (_newPinController.text != _confirmPinController.text) {
      _showResultDialog("Error", "PIN Baru dan Konfirmasi tidak cocok.");
      return;
    }

    setState(() => _isSaving = true);
    try {
      final docRef = FirebaseFirestore.instance.collection('app_config').doc('settings');
      final doc = await docRef.get();
      
      final currentHash = doc.data()?['managementPinHash'];
      // Jika belum ada PIN (setup awal), kita izinkan langsung set
      if (currentHash != null) {
        if (_hashPin(_oldPinController.text) != currentHash) {
          if (mounted) _showResultDialog("Gagal", "PIN Lama salah.");
          setState(() => _isSaving = false);
          return;
        }
      }

      await docRef.update({'managementPinHash': _hashPin(_newPinController.text)});
      
      if (mounted) {
        await _showResultDialog("Berhasil", "PIN Keamanan berhasil diperbarui.", isSuccess: true);
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) _showResultDialog("Error", "Gagal mengganti PIN: $e");
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(title: const Text("Ganti PIN Keamanan", style: TextStyle(color: Colors.white)), backgroundColor: colorPrimary, iconTheme: const IconThemeData(color: Colors.white)),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          padding: const EdgeInsets.all(32),
          child: Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_reset, size: 60, color: colorPrimary),
                    const SizedBox(height: 16),
                    const Text("Update PIN Admin", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Text("Masukkan 6 digit angka untuk keamanan.", style: TextStyle(color: Colors.grey)),
                    const SizedBox(height: 32),
                    
                    _buildPinField("PIN Lama", _oldPinController),
                    const SizedBox(height: 16),
                    _buildPinField("PIN Baru", _newPinController),
                    const SizedBox(height: 16),
                    _buildPinField("Konfirmasi PIN Baru", _confirmPinController),
                    
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _changePin,
                        style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white),
                        child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text("SIMPAN PIN BARU"),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPinField(String label, TextEditingController controller) {
    return TextFormField(
      controller: controller,
      obscureText: true,
      keyboardType: TextInputType.number,
      maxLength: 6,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        counterText: "",
        prefixIcon: const Icon(Icons.password),
      ),
      validator: (val) => (val == null || val.length < 6) ? "Wajib 6 digit angka" : null,
    );
  }
}