// File: lib/web/admin/manajemen/manajemen_ganti_pin_page.dart
// ignore_for_file: use_build_context_synchronously

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/web/app_colors.dart';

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
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _oldPinController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  String _hashPin(String pin) {
    final bytes = utf8.encode(pin);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<void> _changePin() async {
    if (!_formKey.currentState!.validate()) return;

    if (_newPinController.text != _confirmPinController.text) {
      _showSnack("PIN Baru dan Konfirmasi tidak cocok.", isError: true);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final docRef = FirebaseFirestore.instance.collection('app_config').doc('settings');
      final doc = await docRef.get();
      
      if (!doc.exists) {
        await docRef.set({'managementPinHash': _hashPin(_newPinController.text)});
      } else {
        final currentHash = doc.data()?['managementPinHash'];
        if (currentHash != null) {
          if (_hashPin(_oldPinController.text) != currentHash) {
            _showSnack("PIN Lama salah.", isError: true);
            setState(() => _isSaving = false);
            return;
          }
        }
        await docRef.update({'managementPinHash': _hashPin(_newPinController.text)});
      }

      _showSnack("PIN berhasil diperbarui!", isError: false);
      Navigator.pop(context);
    } catch (e) {
      _showSnack("Error: $e", isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSnack(String msg, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: isError ? colorError : Colors.green),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text("Keamanan Dashboard", style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        backgroundColor: colorSurfaceContainerLowest,
        foregroundColor: colorOnSurface,
        elevation: 0,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Column(
              children: [
                _buildSecurityInfo(), // Metode ini sekarang sudah ada
                const SizedBox(height: 32),
                Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: colorSurfaceContainerLowest,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.5)),
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Ganti PIN Admin", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 32),
                        _buildInputField("PIN Saat Ini", _oldPinController, _obscureOld, () => setState(() => _obscureOld = !_obscureOld)),
                        const SizedBox(height: 20),
                        _buildInputField("PIN Baru", _newPinController, _obscureNew, () => setState(() => _obscureNew = !_obscureNew)),
                        const SizedBox(height: 20),
                        _buildInputField("Konfirmasi PIN Baru", _confirmPinController, _obscureConfirm, () => setState(() => _obscureConfirm = !_obscureConfirm)),
                        const SizedBox(height: 40),
                        SizedBox(
                          width: double.infinity,
                          height: 55,
                          child: ElevatedButton(
                            onPressed: _isSaving ? null : _changePin,
                            style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white),
                            child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text("SIMPAN PIN"),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSecurityInfo() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
      ),
      child: const Row(
        children: [
          Icon(Icons.shield_rounded, color: Colors.amber, size: 30),
          SizedBox(width: 16),
          Expanded(child: Text("PIN dienkripsi SHA-256. Tidak ada yang bisa melihat PIN asli Anda.", style: TextStyle(fontSize: 12))),
        ],
      ),
    );
  }

  Widget _buildInputField(String label, TextEditingController controller, bool obscure, VoidCallback onToggle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: colorOutline)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: obscure,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: InputDecoration(
            filled: true,
            fillColor: colorSurfaceContainerLow,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            counterText: "",
            suffixIcon: IconButton(icon: Icon(obscure ? Icons.visibility_off : Icons.visibility), onPressed: onToggle),
          ),
          validator: (val) => (val == null || val.length < 6) ? "Harus 6 digit" : null,
        ),
      ],
    );
  }
}