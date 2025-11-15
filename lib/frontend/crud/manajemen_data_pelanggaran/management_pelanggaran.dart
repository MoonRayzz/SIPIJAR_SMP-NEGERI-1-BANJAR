// File: lib/frontend/crud/manajemen_data_pelanggaran/management_pelanggaran.dart
// VERSI 5.0 (OPTIMASI HAPUS & SINKRONISASI POIN)
// 1. (V4.1) Menggunakan `_showResultDialog` dan fitur Hapus per Bulan (termasuk fix).
// 2. (V5.0) Mengubah `_deleteReport(String docId)` secara fundamental.
// 3. (V5.0) `_deleteReport` sekarang membaca dokumen laporan terlebih dahulu
//    untuk mendapatkan `studentRef` dan `violationPoints`.
// 4. (V5.0) Menggunakan `WriteBatch` untuk:
//    a. Menghapus dokumen laporan (batch.delete).
//    b. Memperbarui `totalViolationPoints` di dokumen siswa terkait
//       menggunakan `FieldValue.increment(-poinYangDihapus)` (batch.update).
// 5. (V5.0) Memperbarui pesan sukses di `_showResultDialog` setelah hapus.

import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'edit_report_page.dart'; // Halaman Edit

class ViolationManagementPage extends StatefulWidget {
  const ViolationManagementPage({super.key});

  @override
  State<ViolationManagementPage> createState() => _ViolationManagementPageState();
}

class _ViolationManagementPageState extends State<ViolationManagementPage> {
  final CollectionReference _reportsCollection =
      FirebaseFirestore.instance.collection('violation_reports');

  // --- State untuk Filter & Search ---
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedMonthYear; // Format "YYYY-MM"
  List<DropdownMenuItem<String>> _monthYearOptions = [
    const DropdownMenuItem(value: null, child: Text("Semua Bulan")),
  ];
  bool _isFetchingMonths = true;
  Timer? _debounce;

  // --- State BARU untuk Hapus per Bulan ---
  bool _isDeletingMonth = false;
  // --- Akhir State Baru ---

  @override
  void initState() {
    super.initState();
    _fetchDistinctMonths();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _fetchDistinctMonths() async {
    if (!_isFetchingMonths) setState(() => _isFetchingMonths = true);
    try {
      QuerySnapshot snapshot = await _reportsCollection
          .orderBy('violationDate', descending: true)
          .get();

      Set<String> uniqueMonths = {};
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>?;
        final date = (data?['violationDate'] as Timestamp?)?.toDate();
        if (date != null) {
          uniqueMonths.add(DateFormat('yyyy-MM').format(date));
        }
      }

      List<DropdownMenuItem<String>> options = [
        const DropdownMenuItem(value: null, child: Text("Semua Bulan")),
      ];
      List<String> sortedMonths = uniqueMonths.toList()..sort((a, b) => b.compareTo(a));

      for (String monthYear in sortedMonths) {
        try {
          DateTime date = DateFormat('yyyy-MM').parse(monthYear);
          String displayMonth = DateFormat('MMMM yyyy', 'id_ID').format(date);
          options.add(DropdownMenuItem(value: monthYear, child: Text(displayMonth)));
        } catch (e) {
          print("Error parsing month: $monthYear");
          options.add(DropdownMenuItem(value: monthYear, child: Text(monthYear)));
        }
      }

      if (mounted) {
        setState(() {
          _monthYearOptions = options;
          _isFetchingMonths = false;
        });
      }
    } catch (e) {
      print("Error fetching distinct months: $e");
      if (mounted) {
        setState(() => _isFetchingMonths = false);
        _showResultDialog(
          title: 'Gagal Memuat',
          message: 'Gagal memuat filter bulan: $e',
        );
      }
    }
  }

  _onSearchChanged() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted && _searchController.text != _searchQuery) {
        setState(() {
          _searchQuery = _searchController.text;
        });
      }
    });
  }

  // --- PERUBAHAN SIGNIFIKAN DI FUNGSI INI (V5.0) ---
  Future<void> _deleteReport(String docId) async {
    bool confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Hapus Laporan?'),
            content: const Text(
                'Anda yakin ingin menghapus laporan pelanggaran ini secara permanen? Poin siswa terkait juga akan dikurangi.'),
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
        false;

    if (!confirm) return; // Jika batal, hentikan

    try {
      // 1. Ambil referensi dan data laporan yang akan dihapus
      final DocumentReference reportRef = _reportsCollection.doc(docId);
      final DocumentSnapshot reportSnap = await reportRef.get();

      if (!reportSnap.exists || reportSnap.data() == null) {
        if (mounted) {
          _showResultDialog(
              title: 'Gagal',
              message: 'Laporan tidak ditemukan (mungkin sudah dihapus).');
        }
        return;
      }

      // 2. Dapatkan data yang diperlukan untuk update poin siswa
      final reportData = reportSnap.data() as Map<String, dynamic>;
      final DocumentReference? studentRef =
          reportData['studentRef'] as DocumentReference?;
      final int pointsToDecrement =
          (reportData['violationPoints'] as num?)?.toInt() ?? 0;

      // 3. Buat WriteBatch
      final WriteBatch batch = FirebaseFirestore.instance.batch();

      // 4. Tambahkan operasi Hapus Laporan
      batch.delete(reportRef);

      // 5. Tambahkan operasi Update Poin Siswa (jika ref ada dan poin > 0)
      if (studentRef != null && pointsToDecrement != 0) {
        batch.update(studentRef, {
          'totalViolationPoints': FieldValue.increment(-pointsToDecrement)
        });
        print("Mengurangi $pointsToDecrement poin dari siswa ${studentRef.id}");
      }

      // 6. Commit batch
      await batch.commit();

      if (mounted) {
        _showResultDialog(
            title: 'Berhasil',
            message:
                'Laporan berhasil dihapus dan poin siswa telah diperbarui.',
            isSuccess: true);
      }
    } catch (e) {
      if (mounted) {
        _showResultDialog(
            title: 'Gagal', message: 'Gagal menghapus laporan: $e');
      }
    }
  }
  // --- AKHIR PERUBAHAN ---

  // --- FUNGSI BARU: Konfirmasi Hapus per Bulan ---
  Future<void> _confirmDeleteByMonth() async {
    if (_selectedMonthYear == null) return;

    // Cari nama bulan yang lesgkap untuk ditampilkan di dialog
    String monthName = _selectedMonthYear!;
    try {
      final selectedOption = _monthYearOptions.firstWhere(
        (item) => item.value == _selectedMonthYear,
      );
      // Ambil teks dari widget Text di dalam DropdownMenuItem
      monthName = (selectedOption.child as Text).data ?? monthName;
    } catch (e) {
      print("Could not find display name for month: $e");
    }

    bool confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Hapus Laporan 1 Bulan?'),
            content: Text(
                'Anda yakin ingin menghapus SEMUA laporan dari bulan "$monthName"?\n\nPERINGATAN: Aksi ini TIDAK akan mengembalikan (mengurangi) poin siswa. Gunakan fitur "Hitung Ulang Poin" di Manajemen Siswa setelah ini.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Batal')),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: ElevatedButton.styleFrom(
                    backgroundColor: colorError,
                    foregroundColor: Colors.white),
                child: const Text('Ya, Hapus Semua'),
              ),
            ],
          ),
        ) ??
        false;

    if (confirm) {
      // Jika dikonfirmasi, panggil fungsi eksekusi
      await _executeDeleteByMonth();
    }
  }
  // --- AKHIR FUNGSI BARU ---

  // --- FUNGSI BARU: Eksekusi Hapus per Bulan dengan Batch ---
  Future<void> _executeDeleteByMonth() async {
    if (_selectedMonthYear == null) return;
    setState(() => _isDeletingMonth = true);

    try {
      // 1. Tentukan rentang tanggal
      DateTime startDate = DateFormat('yyyy-MM').parse(_selectedMonthYear!);
      DateTime endDate = DateTime(startDate.year, startDate.month + 1, 1);

      // 2. Query semua dokumen dalam rentang tersebut
      Query query = _reportsCollection
          .where('violationDate',
              isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
          .where('violationDate', isLessThan: Timestamp.fromDate(endDate));

      QuerySnapshot snapshot = await query.get();
      int deletedCount = snapshot.docs.length;

      if (deletedCount == 0) {
        if (mounted) {
          _showResultDialog(
              title: 'Tidak Ada Data',
              message:
                  'Tidak ada laporan yang ditemukan untuk dihapus pada bulan ini.');
        }
        setState(() => _isDeletingMonth = false); // Hentikan loading
        return; // Hentikan fungsi jika tidak ada yang dihapus
      }

      // 3. Hapus menggunakan WriteBatch
      WriteBatch batch = FirebaseFirestore.instance.batch();
      int batchCount = 0;
      int batchLimit = 400;

      for (int i = 0; i < snapshot.docs.length; i++) {
        batch.delete(snapshot.docs[i].reference);
        batchCount++;

        if (batchCount >= batchLimit || i == snapshot.docs.length - 1) {
          await batch.commit();
          print("Batch delete commit ($batchCount docs)");
          if (i < snapshot.docs.length - 1) {
            batch = FirebaseFirestore.instance.batch();
            batchCount = 0;
            await Future.delayed(const Duration(milliseconds: 50));
          }
        }
      }

      // 4. Tampilkan hasil
      if (mounted) {
        _showResultDialog(
          title: 'Berhasil',
          message:
              '$deletedCount laporan pelanggaran berhasil dihapus secara permanen.\n\nDisarankan menjalankan "Hitung Ulang Poin" di Manajemen Siswa.',
          isSuccess: true,
        );
        // Reset filter bulan dan segarkan daftar bulan
        setState(() => _selectedMonthYear = null);
        _fetchDistinctMonths();
      }
    } catch (e) {
      print("Error deleting reports by month: $e");
      if (mounted) {
        _showResultDialog(title: 'Gagal', message: 'Terjadi error: $e');
      }
    } finally {
      if (mounted) setState(() => _isDeletingMonth = false);
    }
  }

  // --- Akhir Fungsi Baru ---

  void _showDetailDialog(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>?;
    if (data == null) {
      _showResultDialog(title: 'Error', message: 'Data laporan tidak valid.');
      return;
    }
    final studentName = data['studentName'] ?? 'N/A';
    final className = data['className'] ?? 'N/A';
    final teacherName = data['reportingTeacherName'] ?? 'N/A';
    final category = data['violationCategory'] ?? 'N/A';
    final description = data['violationDescription'] ?? 'N/A';
    final points = data['violationPoints']?.toString() ?? '0';
    final status = data['status'] ?? 'N/A';
    final photoBase64 = data['photoBase64'] as String?;
    final date = (data['violationDate'] as Timestamp?)?.toDate();
    final formattedDate = date != null
        ? DateFormat('EEEE, d MMMM yyyy, HH:mm', 'id_ID').format(date)
        : 'Tanggal tidak valid';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(24.0, 16.0, 24.0, 8.0),
        contentPadding: const EdgeInsets.fromLTRB(24.0, 0.0, 24.0, 16.0),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Detail Laporan',
                style: TextStyle(fontSize: 16, color: Colors.black54)),
            Text(studentName,
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: ListBody(
            children: <Widget>[
              if (photoBase64 != null && photoBase64.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(bottom: 16.0, top: 8.0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8.0),
                      child: Image.memory(base64Decode(photoBase64)),
                    )),
              _buildDetailRow('Tanggal', formattedDate),
              _buildDetailRow('Siswa', '$studentName ($className)'),
              _buildDetailRow('Pelapor', teacherName),
              _buildDetailRow('Kategori', category),
              _buildDetailRow('Pelanggaran', description),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: RichText(
                  text: TextSpan(
                    style:
                        DefaultTextStyle.of(context).style.copyWith(fontSize: 14),
                    children: <TextSpan>[
                      const TextSpan(
                          text: 'Poin: ',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      TextSpan(
                          text: points,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: colorError,
                              fontSize: 16)),
                    ],
                  ),
                ),
              ),
              _buildDetailRow('Status', status),
            ],
          ),
        ),
        actions: [
          TextButton(
              child: const Text('Tutup'),
              onPressed: () => Navigator.of(context).pop()),
          ElevatedButton.icon(
            icon: const Icon(Icons.edit, size: 18),
            label: const Text('Edit'),
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => EditReportPage(reportDoc: doc)),
              );
            },
          )
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: RichText(
        text: TextSpan(
          style: DefaultTextStyle.of(context).style.copyWith(fontSize: 14),
          children: <TextSpan>[
            TextSpan(
                text: '$label: ',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.black54)),
            TextSpan(text: value, style: const TextStyle(color: Colors.black87)),
          ],
        ),
      ),
    );
  }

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
                color: isSuccess ? Colors.green[600] : colorError),
            const SizedBox(width: 10),
            Text(title),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('Manajemen Pelanggaran',
            style: TextStyle(color: Colors.white)),
        backgroundColor: colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight + 10),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8.0, 0, 8.0, 12.0),
            // --- PERUBAHAN DI DALAM ROW INI ---
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10.0),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedMonthYear,
                        isExpanded: true,
                        hint: const Text('Filter Bulan'),
                        items: _isFetchingMonths
                            ? [
                                const DropdownMenuItem(
                                    value: null, child: Text('Memuat...'))
                              ]
                            : _monthYearOptions,
                        onChanged: _isFetchingMonths
                            ? null
                            : (value) {
                                setState(() {
                                  _selectedMonthYear = value;
                                });
                              },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Cari siswa (case-insensitive)...', // Update hint
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 20),
                              tooltip: 'Hapus Pencarian',
                              onPressed: () {
                                _searchController.clear();
                              })
                          : null,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none),
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 10.0),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // --- WIDGET BARU UNTUK HAPUS PER BULAN ---
                if (_isDeletingMonth) // Tampilkan loading
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.0),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    ),
                  )
                else // Tampilkan tombol
                  IconButton(
                    icon: const Icon(Icons.delete_sweep_rounded),
                    tooltip: 'Hapus Laporan Bulan Ini',
                    // Hanya aktif jika bulan dipilih DAN tidak sedang loading
                    onPressed:
                        (_selectedMonthYear == null || _isFetchingMonths)
                            ? null
                            : _confirmDeleteByMonth,
                    // Beri warna error jika aktif, abu-abu jika non-aktif
                    color: (_selectedMonthYear != null && !_isFetchingMonths)
                        ? colorError
                        : Colors.white.withOpacity(0.5),
                  ),
                // --- AKHIR WIDGET BARU ---
              ],
            ),
            // --- AKHIR PERUBAHAN ROW ---
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _buildFilteredStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            // Tampilkan pesan error jika query gagal (misal: index belum ada)
            String errorMessage = 'Error: ${snapshot.error}';
            if (snapshot.error.toString().contains('requires an index')) {
              errorMessage =
                  'Pencarian gagal: Index Firestore belum dibuat. Cek Debug Console untuk link.';
            }
            return Center(
                child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(errorMessage, textAlign: TextAlign.center),
            ));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            String message = 'Belum ada laporan pelanggaran.';
            if (_selectedMonthYear != null || _searchQuery.isNotEmpty) {
              message = 'Tidak ada laporan yang cocok dengan filter.';
            }
            return Center(child: Text(message));
          }

          List<dynamic> groupedItems = [];
          String? currentMonthHeader;

          for (var doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>?;
            final date = (data?['violationDate'] as Timestamp?)?.toDate();
            if (date == null) continue;

            if (_selectedMonthYear == null) {
              final monthHeader = DateFormat('MMMM yyyy', 'id_ID').format(date);
              if (monthHeader != currentMonthHeader) {
                currentMonthHeader = monthHeader;
                groupedItems.add(monthHeader);
              }
            }
            groupedItems.add(doc);
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 100),
            itemCount: groupedItems.length,
            itemBuilder: (context, index) {
              final item = groupedItems[index];

              if (item is String) {
                return Padding(
                  padding:
                      const EdgeInsets.only(left: 8.0, top: 16, bottom: 8),
                  child: Text(item,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: colorPrimary,
                          fontSize: 16)),
                );
              }

              if (item is DocumentSnapshot) {
                final doc = item;
                final data = doc.data() as Map<String, dynamic>?;
                if (data == null) {
                  return const Card(
                      child:
                          ListTile(title: Text("Error: Data laporan tidak valid")));
                }
                final date = (data['violationDate'] as Timestamp?)?.toDate();
                final formattedDate =
                    date != null ? DateFormat('d MMM', 'id_ID').format(date) : '??';
                final points = data['violationPoints']?.toString() ?? '0';
                final studentName = data['studentName'] ?? 'Nama?';
                final description =
                    data['violationDescription'] ?? 'Pelanggaran?';
                final reporterName =
                    data['reportingTeacherName'] ?? 'Pelapor?';

                return Theme(
                  data: Theme.of(context).copyWith(
                      splashColor: colorPrimary.withOpacity(0.1),
                      highlightColor: colorPrimary.withOpacity(0.05)),
                  child: Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    elevation: 1.5,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: colorError.withOpacity(0.1),
                        child: Text(points,
                            style: const TextStyle(
                                color: colorError,
                                fontWeight: FontWeight.bold,
                                fontSize: 12)),
                      ),
                      title: Text(studentName,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('$description\nOleh: $reporterName',
                          style: TextStyle(color: Colors.grey[700])),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(formattedDate,
                              style:
                                  const TextStyle(color: Colors.grey, fontSize: 12)),
                          IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  color: colorError, size: 20),
                              tooltip: 'Hapus Laporan',
                              // Panggil fungsi delete di sini
                              onPressed: () => _deleteReport(doc.id)),
                        ],
                      ),
                      onTap: () => _showDetailDialog(doc),
                      isThreeLine: true,
                    ),
                  ),
                );
              }
              return Container();
            },
          );
        },
      ),
    );
  }

  // --- (Tidak ada perubahan di _buildFilteredStream) ---
  Stream<QuerySnapshot> _buildFilteredStream() {
    Query query = _reportsCollection.orderBy('violationDate', descending: true);

    if (_selectedMonthYear != null) {
      try {
        DateTime startDate = DateFormat('yyyy-MM').parse(_selectedMonthYear!);
        DateTime endDate = DateTime(startDate.year, startDate.month + 1, 1);
        print("Filtering by month: Start=$startDate, End=$endDate");
        query = query
            .where('violationDate',
                isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
            .where('violationDate', isLessThan: Timestamp.fromDate(endDate));
      } catch (e) {
        print("Error parsing selected month: $_selectedMonthYear");
      }
    }

    if (_searchQuery.isNotEmpty) {
      String searchLower = _searchQuery.toLowerCase();
      print("Applying search filter for studentName_lowercase: $searchLower");
      query = query
          .where('studentName_lowercase', isGreaterThanOrEqualTo: searchLower)
          .where('studentName_lowercase',
              isLessThanOrEqualTo: '$searchLower\uf8ff');
      print("INFO: Case-insensitive search applied. Ensure Firestore index exists.");
    }

    return query.snapshots();
  }
  // --- AKHIR PERUBAHAN ---

} // Akhir State Class