// File: lib/web/admin/tabs/tab_penanganan_kasus.dart
import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/web/app_colors.dart';
import 'package:sipijar/web/utils/skeleton_loader.dart';

class TabPenangananKasus extends StatefulWidget {
  final int initialIndex;
  const TabPenangananKasus({super.key, this.initialIndex = 0});

  @override
  State<TabPenangananKasus> createState() => TabPenangananKasusState();
}

class TabPenangananKasusState extends State<TabPenangananKasus> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  bool _isUnlocked = false;
  bool _isLoading = true;
  
  List<DocumentSnapshot> _studentsData = [];
  StreamSubscription? _studentSub;

  @override
  void initState() {
    super.initState();
    // Tidak langsung panggil sync di sini, tunggu sampai PIN terbuka
  }

  @override
  void dispose() {
    _studentSub?.cancel();
    super.dispose();
  }

  // --- 1. REALTIME SYNC (OFFLINE-FIRST) ---
  void _startRealtimeSync() {
    if (_studentSub != null) return; 
    
    _studentSub = _firestore.collection('students')
        .where('totalViolationPoints', isGreaterThanOrEqualTo: 21)
        .snapshots(includeMetadataChanges: true)
        .listen((snap) {
      if (mounted) {
        setState(() {
          _studentsData = snap.docs;
          _isLoading = false; 
        });
      }
    });
  }

  // --- 2. SISTEM KEAMANAN ---
  void lock() {
    if (mounted) {
      setState(() {
        _isUnlocked = false;
        _isLoading = true; 
        _studentsData.clear();
      });
      _studentSub?.cancel();
      _studentSub = null;
    }
  }

  String _hashPin(String pin) {
    return sha256.convert(utf8.encode(pin)).toString();
  }

  Future<void> _unlockTab() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _PinVerificationDialog(hashFunction: _hashPin),
    );
    if (result == true && mounted) {
      setState(() => _isUnlocked = true);
      _startRealtimeSync(); 
    }
  }

  // --- 3. UI/UX: LOADING OVERLAY SAAT DIPROSES ---
  void _showProcessingDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.1), 
      barrierDismissible: false,
      // PERBAIKAN ERROR CONST DI SINI:
      builder: (c) => Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: const CircularProgressIndicator(color: colorPrimary),
        )
      ),
    );
  }

  Future<void> _showResultDialog(String title, String message, {bool isSuccess = false}) async {
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(children: [Icon(isSuccess ? Icons.check_circle : Icons.error, color: isSuccess ? Colors.green : colorError), const SizedBox(width: 10), Text(title)]),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
      ),
    );
  }

  // --- 4. AKSI KANBAN ---
  Future<void> _updateStudentStatus(DocumentSnapshot doc, int nextLevel, String actionLabel) async {
    bool confirm = await showDialog(context: context, builder: (ctx) => AlertDialog(
      title: Text("Konfirmasi $actionLabel"),
      content: Text("Proses siswa ini menjadi: $actionLabel?"),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white), child: const Text("Ya, Proses")),
      ],
    )) ?? false;

    if (!confirm) return;
    
    if (!mounted) return;
    _showProcessingDialog(context); 
    
    try {
      await _firestore.collection('students').doc(doc.id).update({'processingLevel': nextLevel, 'lastActionDate': FieldValue.serverTimestamp()});
      if (mounted) Navigator.pop(context); 
      _showResultDialog("Berhasil", "Status siswa berhasil diperbarui.", isSuccess: true);
    } catch (e) {
      if (mounted) Navigator.pop(context); 
      _showResultDialog("Gagal", "Terjadi kesalahan: $e");
    }
  }

  Future<void> _resetStudentCase(DocumentSnapshot doc) async {
    bool confirm = await showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("Hapus/Reset Kasus"),
      content: const Text("Tindakan ini akan me-reset Poin menjadi 0 dan Level menjadi Normal. Lanjutkan?"),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Batal")),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white), child: const Text("Ya, Reset")),
      ],
    )) ?? false;

    if (!confirm) return;
    
    if (!mounted) return;
    _showProcessingDialog(context);
    
    try {
      await _firestore.collection('students').doc(doc.id).update({'totalViolationPoints': 0, 'processingLevel': 0, 'lastActionDate': null});
      if (mounted) Navigator.pop(context);
      _showResultDialog("Dihapus", "Data kasus siswa berhasil direset.", isSuccess: true);
    } catch (e) {
      if (mounted) Navigator.pop(context);
      _showResultDialog("Gagal", "Gagal mereset: $e");
    }
  }

  bool _needsAction(int points, int level) {
    if (level == 4) return false;
    if (points >= 61 && level < 3) return true;
    if (points >= 41 && level < 2) return true;
    if (points >= 21 && level < 1) return true;
    if (points >= 61 && level == 3) return true;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (!_isUnlocked) return _buildLockScreen();

    final awaiting = _studentsData.where((d) => _needsAction((d.data() as Map)['totalViolationPoints'] ?? 0, (d.data() as Map)['processingLevel'] ?? 0)).toList();
    final sp1 = _studentsData.where((d) => (d.data() as Map)['processingLevel'] == 1 && !_needsAction((d.data() as Map)['totalViolationPoints'] ?? 0, 1)).toList();
    final sp2 = _studentsData.where((d) => (d.data() as Map)['processingLevel'] == 2 && !_needsAction((d.data() as Map)['totalViolationPoints'] ?? 0, 2)).toList();
    final critical = _studentsData.where((d) => (d.data() as Map)['processingLevel'] == 3 || (d.data() as Map)['processingLevel'] == 4).toList();

    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Papan Penanganan Kasus", style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: colorOnSurface)),
                  SizedBox(height: 4),
                  Text("Pantau dan kelola status kedisiplinan kritis siswa secara real-time.", style: TextStyle(color: colorOnSurfaceVariant, fontWeight: FontWeight.w500)),
                ],
              ),
              OutlinedButton.icon(
                onPressed: lock,
                icon: const Icon(Icons.lock_outline, size: 18),
                label: const Text("Kunci Sesi"),
                style: OutlinedButton.styleFrom(foregroundColor: colorError, side: const BorderSide(color: colorError, width: 1.5), padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16)),
              )
            ],
          ),
          const SizedBox(height: 32),
          
          Expanded(
            child: _isLoading
              ? _buildSkeletonKanban()
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildKanbanColumn("Perlu Tindakan", awaiting, colorPrimary, true),
                    const SizedBox(width: 24),
                    _buildKanbanColumn("Status SP 1", sp1, colorWarning, false),
                    const SizedBox(width: 24),
                    _buildKanbanColumn("Status SP 2", sp2, Colors.orange, false),
                    const SizedBox(width: 24),
                    _buildKanbanColumn("Kritis (>61 Pts)", critical, colorError, false),
                  ],
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonKanban() {
    return Row(
      children: List.generate(4, (index) => Expanded(
        child: Container(
          margin: EdgeInsets.only(right: index < 3 ? 24 : 0),
          decoration: BoxDecoration(color: colorSurfaceContainerLow, borderRadius: BorderRadius.circular(16)),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SkeletonUI(width: 100, height: 20),
                    SkeletonUI(width: 24, height: 24, borderRadius: BorderRadius.circular(8)),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: 3, 
                  itemBuilder: (context, i) => Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(12)),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            SkeletonUI(width: 36, height: 36, borderRadius: BorderRadius.all(Radius.circular(18))),
                            SizedBox(width: 12),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SkeletonUI(width: 120, height: 14), SizedBox(height: 6), SkeletonUI(width: 60, height: 10)])),
                          ],
                        ),
                        SizedBox(height: 16),
                        SkeletonUI(width: double.infinity, height: 30, borderRadius: BorderRadius.all(Radius.circular(8))),
                      ],
                    ),
                  ),
                ),
              )
            ],
          ),
        ),
      )),
    );
  }

  Widget _buildKanbanColumn(String title, List<DocumentSnapshot> students, Color accentColor, bool isActionCol) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(color: colorSurfaceContainerLow, borderRadius: BorderRadius.circular(16)),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(width: 4, height: 20, decoration: BoxDecoration(color: accentColor, borderRadius: BorderRadius.circular(4))),
                      const SizedBox(width: 8),
                      Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: colorSurfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
                    child: Text("${students.length}", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  )
                ],
              ),
            ),
            Expanded(
              child: students.isEmpty
                ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.check_circle_outline, color: colorOutlineVariant, size: 40), const SizedBox(height: 8), const Text("Kosong", style: TextStyle(color: colorOutline, fontWeight: FontWeight.bold))]))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: students.length,
                    itemBuilder: (context, index) {
                      final doc = students[index];
                      final data = doc.data() as Map<String, dynamic>;
                      final points = (data['totalViolationPoints'] as num?)?.toInt() ?? 0;
                      final level = (data['processingLevel'] as num?)?.toInt() ?? 0;
                      return _buildKanbanCard(doc, data, points, level, accentColor, isActionCol);
                    },
                  ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildKanbanCard(DocumentSnapshot doc, Map<String, dynamic> data, int points, int level, Color accent, bool isActionCol) {
    String btnLabel = "Proses";
    int nextLvl = level + 1;
    if (points >= 61 && level == 3) { btnLabel = "TINDAKAN DO"; nextLvl = 4; } 
    else if (points >= 61) { btnLabel = "Proses SP 3"; nextLvl = 3; } 
    else if (points >= 41) { btnLabel = "Proses SP 2"; nextLvl = 2; } 
    else if (points >= 21) { btnLabel = "Proses SP 1"; nextLvl = 1; }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(12), border: Border(left: BorderSide(color: accent, width: 4)), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 2))]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(radius: 18, backgroundColor: accent.withValues(alpha: 0.1), child: Icon(Icons.person, color: accent, size: 20)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(data['studentName'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text("NISN: ${data['nisn'] ?? '-'}", style: const TextStyle(fontSize: 10, color: colorOutline)),
                  ],
                ),
              ),
              IconButton(icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red), constraints: const BoxConstraints(), padding: EdgeInsets.zero, tooltip: "Reset Kasus", onPressed: () => _resetStudentCase(doc))
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: accent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)), child: Row(children: [Icon(Icons.stars, size: 14, color: accent), const SizedBox(width: 4), Text("$points Pts", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: accent))])),
              if (!isActionCol)
                Text(level == 4 ? "DO/Pindah" : "Tahap Aman", style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: colorOutline))
            ],
          ),
          if (isActionCol) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => _updateStudentStatus(doc, nextLvl, btnLabel),
                style: ElevatedButton.styleFrom(backgroundColor: nextLvl == 4 ? Colors.red : colorPrimary, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                child: Text(btnLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            )
          ]
        ],
      ),
    );
  }

  Widget _buildLockScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(padding: const EdgeInsets.all(30), decoration: const BoxDecoration(color: colorSurfaceContainerLow, shape: BoxShape.circle), child: const Icon(Icons.gavel_rounded, size: 80, color: colorOutline)),
          const SizedBox(height: 24),
          const Text("Akses Terbatas (BK/Kesiswaan)", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: colorOnSurface)),
          const SizedBox(height: 8),
          const Text("Masukkan PIN Keamanan untuk mengakses papan penanganan.", style: TextStyle(fontSize: 14, color: colorOnSurfaceVariant)),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: _unlockTab,
            icon: const Icon(Icons.lock_open, color: Colors.white),
            label: const Text("Buka Akses"),
            style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
          ),
        ],
      ),
    );
  }
}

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
    try {
      final doc = await FirebaseFirestore.instance.collection('app_config').doc('settings').get();
      final correctHash = doc.data()?['managementPinHash'];
      if (correctHash == null) throw "PIN belum diset di server.";
      if (widget.hashFunction(_pinController.text.trim()) == correctHash) {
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
      title: const Row(children: [Icon(Icons.lock, color: colorPrimary), SizedBox(width: 10), Text("Verifikasi Akses")]),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text("Masukkan PIN 6 digit Anda."),
          const SizedBox(height: 16),
          TextField(
            controller: _pinController,
            obscureText: true,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
            keyboardType: TextInputType.number,
            decoration: InputDecoration(hintText: "••••••", counterText: "", errorText: _errorMsg, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
            onSubmitted: (_) => _checkPin(),
            autofocus: true,
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Batal")),
        ElevatedButton(onPressed: _isChecking ? null : _checkPin, style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white), child: _isChecking ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text("Verifikasi")),
      ],
    );
  }
}