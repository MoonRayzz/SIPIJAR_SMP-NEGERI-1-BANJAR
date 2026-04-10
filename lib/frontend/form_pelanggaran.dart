// File: lib/frontend/form_pelanggaran.dart
// VERSI 10.0 (OPTIMASI SPLIT BASE64 & MEMORY)
// 1. Memisahkan penyimpanan foto ke koleksi 'violation_photos' agar list laporan ringan.
// 2. Menambahkan dispose() untuk mencegah kebocoran memori.
// 3. Tetap mempertahankan fitur transaksi, fix jam 00:00, dan WA dari Versi 9.1.

// ignore_for_file: unnecessary_cast, prefer_iterable_wheretype, unnecessary_string_escapes, deprecated_member_use, use_build_context_synchronously

import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_colors.dart'; // Pastikan path benar

class FormPelanggaran extends StatefulWidget {
  const FormPelanggaran({super.key});
  @override
  State<FormPelanggaran> createState() => _FormPelanggaranState();
}

class _FormPelanggaranState extends State<FormPelanggaran> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final List<String> _gradeLevels = ['VII', 'VIII', 'IX'];
  List<DocumentSnapshot> _classes = [];
  List<DocumentSnapshot> _students = [];
  List<DocumentSnapshot> _violationCategories = [];
  List<Map<String, dynamic>> _specificViolations = [];
  List<DocumentSnapshot> _teachers = [];

  String? _selectedGradeLevel;
  DocumentSnapshot? _selectedClass;
  DocumentSnapshot? _selectedStudent;
  DocumentSnapshot? _selectedViolationCategory;
  Map<String, dynamic>? _selectedViolation;
  DocumentSnapshot? _selectedTeacher;

  final TextEditingController _tanggalController = TextEditingController();
  File? _selectedImage;
  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchInitialData();
    _tanggalController.text =
        DateFormat('d MMMM yyyy', 'id_ID').format(DateTime.now());
  }

  // --- PERBAIKAN MEMORY: Dispose Controller ---
  @override
  void dispose() {
    _tanggalController.dispose();
    super.dispose();
  }

  // --- FUNGSI HELPER POP-UP ---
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
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 18)),
            ),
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

  // --- FUNGSI HELPER KONFIRMASI WA ---
  Future<void> _showConfirmWaDialog({
    required Map<String, dynamic> classData,
    required String message,
    required String phone,
  }) async {
    if (!mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.send_rounded, color: Colors.green),
            const SizedBox(width: 10),
            Expanded(
              child: const Text('Kirim Notifikasi WA?'),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
                'Laporan berhasil disimpan. Kirim notifikasi ke Wali Kelas?'),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Text(
                message,
                style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: const Text('Tutup'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.send, color: Colors.white),
            label: const Text('Kirim WA', style: TextStyle(color: Colors.white)),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green[600]),
            onPressed: () {
              _sendWhatsAppNotification(message, phone);
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }
  // --- AKHIR FUNGSI HELPER KONFIRMASI WA ---

  Future<void> _fetchInitialData() async {
    var categorySnapshot =
        await _firestore.collection('regulation_categories').orderBy('categoryName').get();
    var teacherSnapshot =
        await _firestore.collection('teachers').orderBy('name').get();

    if (mounted) {
      setState(() {
        _violationCategories = categorySnapshot.docs;
        _teachers = teacherSnapshot.docs;
      });
    }
  }

  Future<void> _fetchClasses(String grade) async {
    var classSnapshot = await _firestore
        .collection('classes')
        .where('gradeLevel', isEqualTo: grade)
        .get();
    var docs = classSnapshot.docs;
    docs.sort((a, b) => _compareNumericString(
        (a.data() as Map<String, dynamic>)['className'] ?? '',
        (b.data() as Map<String, dynamic>)['className'] ?? ''));
    if (mounted) {
      setState(() {
        _classes = docs;
        _selectedClass = null;
        _students = [];
        _selectedStudent = null;
      });
    }
  }

  Future<void> _fetchStudents(DocumentSnapshot classDoc) async {
    var studentSnapshot = await _firestore
        .collection('students')
        .where('currentClassRef', isEqualTo: classDoc.reference)
        .orderBy('studentName')
        .get();
    if (mounted) {
      setState(() {
        _students = studentSnapshot.docs;
        _selectedStudent = null;
      });
    }
  }

  void _fetchViolations(DocumentSnapshot categoryDoc) {
    List<dynamic> rulesDynamic =
        (categoryDoc.data() as Map<String, dynamic>)['rules'] ?? [];
    List<Map<String, dynamic>> typedRules = rulesDynamic
        .where((rule) => rule is Map)
        .map((rule) => Map<String, dynamic>.from(rule as Map))
        .toList();
    typedRules.sort((a, b) =>
        (a['description'] as String).compareTo(b['description'] as String));
    if (mounted) {
      setState(() {
        _specificViolations = typedRules;
        _selectedViolation = null;
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final XFile? pickedFile = await _picker.pickImage(source: source);
    if (pickedFile != null && mounted) {
      setState(() {
        _selectedImage = File(pickedFile.path);
      });
    }
  }

  // --- BAGIAN UTAMA YANG DIOPTIMASI (SPLIT PHOTO) ---
  Future<void> _submitReport() async {
    if (_selectedStudent == null ||
        _selectedViolation == null ||
        _selectedTeacher == null ||
        _tanggalController.text.isEmpty ||
        _selectedClass == null) {
      _showResultDialog(
        title: 'Input Tidak Lengkap',
        message:
            'Harap lengkapi semua data yang diperlukan (Siswa, Pelanggaran, Guru, Tanggal, dan Kelas)!',
      );
      return;
    }
    if (mounted) setState(() => _isLoading = true);

    try {
      // 1. Logika Waktu (Fix 00:00)
      DateTime pickedDate =
          DateFormat('d MMMM yyyy', 'id_ID').parse(_tanggalController.text);
      DateTime submissionTime = DateTime.now();
      DateTime combinedDateTime = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        submissionTime.hour, 
        submissionTime.minute, 
        submissionTime.second,
      );

      Timestamp startOfDay = Timestamp.fromDate(
          DateTime(pickedDate.year, pickedDate.month, pickedDate.day, 0, 0, 0));
      Timestamp endOfDay = Timestamp.fromDate(DateTime(
          pickedDate.year, pickedDate.month, pickedDate.day, 23, 59, 59));

      // 2. Cek Duplikat
      var duplicateCheck = await _firestore
          .collection('violation_reports')
          .where('studentRef', isEqualTo: _selectedStudent!.reference)
          .where('violationDescription',
              isEqualTo: _selectedViolation!['description'])
          .where('violationDate', isGreaterThanOrEqualTo: startOfDay)
          .where('violationDate', isLessThanOrEqualTo: endOfDay)
          .get();

      if (duplicateCheck.docs.isNotEmpty && mounted) {
        _showResultDialog(
          title: 'Gagal: Laporan Duplikat',
          message:
              'Siswa ini sudah dilaporkan untuk pelanggaran yang sama hari ini.',
        );
        setState(() => _isLoading = false);
        return;
      }

      // 3. Kompresi Gambar (Tetap dijalankan)
      String? imageBase64;
      if (_selectedImage != null) {
        final filePath = _selectedImage!.absolute.path;
        // Kualitas diturunkan sedikit ke 60 untuk performa
        final compressedBytes =
            await FlutterImageCompress.compressWithFile(filePath, quality: 60);
        if (compressedBytes != null) {
          imageBase64 = base64Encode(compressedBytes);
        }
      }

      // 4. Persiapan Data Laporan
      final studentData = _selectedStudent!.data() as Map<String, dynamic>;
      final classData = _selectedClass!.data() as Map<String, dynamic>;
      final teacherData = _selectedTeacher!.data() as Map<String, dynamic>;
      final String studentNameOriginal = studentData['studentName'] ?? '';
      final int pointsToAdd = (_selectedViolation!['points'] as num).toInt();

      final reportData = {
        'studentRef': _selectedStudent!.reference,
        'classRef': _selectedClass!.reference,
        'teacherRef': _selectedTeacher!.reference,
        'studentName': studentNameOriginal,
        'className': classData['className'],
        'reportingTeacherName': teacherData['name'],
        'studentName_lowercase': studentNameOriginal.toLowerCase(),
        'violationCategory': _selectedViolationCategory!['categoryName'],
        'violationDescription': _selectedViolation!['description'],
        'violationPoints': pointsToAdd,
        'violationDate': Timestamp.fromDate(combinedDateTime),
        
        // --- OPTIMASI: JANGAN simpan base64 di sini! ---
        'photoBase64': null, 
        // Tambahkan flag agar kita tahu laporan ini punya foto atau tidak
        'hasPhoto': imageBase64 != null, 
        
        'status': 'Dilaporkan',
      };

      // 5. Eksekusi Transaksi (Simpan Laporan, Update Poin, Simpan Foto Terpisah)
      final int? newTotalPoints = await _firestore.runTransaction<int?>((transaction) async {
        
        final DocumentReference studentRef = _selectedStudent!.reference;
        // Buat referensi dokumen baru
        final DocumentReference newReportRef = _firestore.collection('violation_reports').doc();

        // Ambil data siswa terbaru untuk update poin
        final DocumentSnapshot studentSnap = await transaction.get(studentRef);
        if (!studentSnap.exists) {
          throw Exception("Dokumen siswa tidak ditemukan!");
        }
        
        final int currentPoints = (studentSnap.data() as Map<String, dynamic>?)?['totalViolationPoints'] ?? 0;
        final int newPoints = currentPoints + pointsToAdd;

        // A. Simpan Laporan Utama (Ringan, tanpa foto)
        transaction.set(newReportRef, reportData);

        // B. Simpan Foto di Koleksi Terpisah (Jika ada)
        if (imageBase64 != null) {
          // Gunakan ID yang sama dengan ID Laporan agar mudah berelasi
          final DocumentReference photoRef = _firestore.collection('violation_photos').doc(newReportRef.id);
          transaction.set(photoRef, {
            'photoBase64': imageBase64,
            'uploadedAt': FieldValue.serverTimestamp(),
          });
        }

        // C. Update Poin Siswa
        transaction.update(studentRef, {'totalViolationPoints': newPoints});
        
        return newPoints;
      });

      if (newTotalPoints == null) {
         throw Exception("Transaksi gagal mengembalikan total poin baru.");
      }
      
      // 6. Notifikasi WA (Tidak Berubah)
      String? homeroomTeacherPhone = classData['homeroomTeacherPhone']?.toString();
      if (homeroomTeacherPhone != null && homeroomTeacherPhone.startsWith('0')) {
        homeroomTeacherPhone = '62${homeroomTeacherPhone.substring(1)}';
      }

      if (homeroomTeacherPhone != null && homeroomTeacherPhone.isNotEmpty) {
        
        int totalPoints = newTotalPoints; 

        String header = "Laporan Pelanggaran SIPIJAR";
        String closingMessage = "\nTotal poin siswa saat ini adalah *$totalPoints*.";
        if (totalPoints >= 20) {
          header = "⚠️ PERHATIAN KHUSUS ⚠️\n$header";
          closingMessage += " Mohon untuk segera ditindaklanjuti.";
        }

        final String message = '''
$header
Yth. Wali Kelas,
Siswa an. *${studentData['studentName']} (${classData['className']})* telah melakukan pelanggaran:
- Pelanggaran: ${_selectedViolation!['description']}
- Poin: +$pointsToAdd
$closingMessage
Dilaporkan oleh: ${teacherData['name']}
-- Terima kasih --
''';
        
        if (mounted) {
           _showConfirmWaDialog(
             classData: classData,
             message: message,
             phone: homeroomTeacherPhone
           );
        }

      } else {
        if (mounted) {
           _showResultDialog(
             title: 'Berhasil',
             message: 'Laporan berhasil dikirim!\n(Notifikasi WA tidak terkirim: No. HP Wali Kelas tidak ditemukan).',
             isSuccess: true,
           );
        }
      }

      // Reset form
      if (mounted) {
        setState(() {
          _selectedGradeLevel = null;
          _classes = [];
          _selectedClass = null;
          _students = [];
          _selectedStudent = null;
          _selectedViolationCategory = null;
          _specificViolations = [];
          _selectedViolation = null;
          _selectedTeacher = null;
          _tanggalController.text =
              DateFormat('d MMMM yyyy', 'id_ID').format(DateTime.now());
          _selectedImage = null;
          _isLoading = false;
        });
      }
      
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        _showResultDialog(
          title: 'Error',
          message: 'Terjadi error saat mengirim laporan: $e',
        );
      }
    }
  }
  // --- AKHIR BAGIAN OPTIMASI ---

  Future<void> _sendWhatsAppNotification(String message, String phone) async {
    final url =
        Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(message)}');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        throw Exception('Could not launch $url');
      }
    } catch (e) {
      if (mounted) {
        _showResultDialog(
          title: 'Gagal Buka WA',
          message:
              'Tidak bisa membuka WhatsApp. Pastikan aplikasi WhatsApp sudah ter-install.\n\Error: $e',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        backgroundColor: colorPrimary,
        title: const Text('Form Laporan Pelanggaran',
            style: TextStyle(color: Colors.white)),
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Image.asset('assets/images/LOGO.png', height: 100),
            const SizedBox(height: 16),
            const Text('SIPIJAR',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333))),
            const Text(
                '"Sistem Informasi Pelanggaran Murid SPENSAJAR"',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.black54)),
            const SizedBox(height: 30),
            _buildDropdownFromSnapshots(
                'GURU PELAPOR', _teachers, _selectedTeacher, 'name',
                (value) => setState(() => _selectedTeacher = value)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              decoration: _buildInputDecoration('TINGKAT KELAS', null),
              value: _selectedGradeLevel,
              hint: const Text('Pilih TINGKAT KELAS'),
              isExpanded: true,
              items: _gradeLevels.map((String grade) {
                return DropdownMenuItem<String>(
                    value: grade, child: Text('Kelas $grade'));
              }).toList(),
              onChanged: (value) {
                if (mounted) {
                  setState(() {
                    _selectedGradeLevel = value;
                  });
                }
                if (value != null) _fetchClasses(value);
              },
            ),
            const SizedBox(height: 16),
            if (_selectedGradeLevel != null) ...[
              _buildDropdownFromSnapshots(
                  'KELAS', _classes, _selectedClass, 'className', (value) {
                if (mounted) {
                  setState(() {
                    _selectedClass = value;
                  });
                }
                if (value != null) _fetchStudents(value);
              }),
              const SizedBox(height: 16),
            ],
            if (_selectedClass != null) ...[
              _buildDropdownFromSnapshots(
                  'NAMA SISWA', _students, _selectedStudent, 'studentName',
                  (value) => setState(() => _selectedStudent = value)),
              const SizedBox(height: 16),
            ],
            _buildDropdownFromSnapshots(
                'KATEGORI PELANGGARAN',
                _violationCategories,
                _selectedViolationCategory,
                'categoryName', (value) {
              if (mounted) {
                setState(() => _selectedViolationCategory = value);
              }
              if (value != null) _fetchViolations(value);
            }),
            const SizedBox(height: 16),
            if (_selectedViolationCategory != null) ...[
              _buildDropdownFromMaps(
                  'JENIS PELANGGARAN',
                  _specificViolations,
                  _selectedViolation,
                  'description',
                  (value) => setState(() => _selectedViolation = value)),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _tanggalController,
              decoration: _buildInputDecoration('Tanggal', Icons.calendar_today),
              readOnly: true,
              onTap: () async {
                DateTime initialDate = DateTime.now();
                try {
                  initialDate = DateFormat('d MMMM yyyy', 'id_ID')
                      .parse(_tanggalController.text);
                } catch (e) {
                  /* ignore */
                }
                DateTime? pickedDate = await showDatePicker(
                    context: context,
                    initialDate: initialDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100));
                if (pickedDate != null && mounted) {
                  setState(() => _tanggalController.text =
                      DateFormat('d MMMM yyyy', 'id_ID').format(pickedDate));
                }
              },
            ),
            const SizedBox(height: 24),
            const Text("TAMBAH FOTO BUKTI",
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xFF333333))),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              height: 200,
              decoration: BoxDecoration(
                  border: Border.all(color: colorAccent),
                  borderRadius: BorderRadius.circular(12)),
              child: _selectedImage != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Image.file(_selectedImage!, fit: BoxFit.contain))
                  : const Center(
                      child: Text('Belum ada foto dipilih',
                          style: TextStyle(color: Colors.black54))),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                OutlinedButton.icon(
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Kamera'),
                    onPressed: () => _pickImage(ImageSource.camera),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: colorPrimary,
                        side: const BorderSide(color: colorPrimary))),
                OutlinedButton.icon(
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Galeri'),
                    onPressed: () => _pickImage(ImageSource.gallery),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: colorPrimary,
                        side: const BorderSide(color: colorPrimary))),
              ],
            ),
            const SizedBox(height: 30),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _submitReport,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: colorPrimary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Submit Laporan',
                          style: TextStyle(fontSize: 18, color: Colors.white)),
                    ),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropdownFromSnapshots(
      String label,
      List<DocumentSnapshot> items,
      DocumentSnapshot? selectedValue,
      String displayField,
      ValueChanged<DocumentSnapshot?> onChanged) {
    return DropdownButtonFormField<DocumentSnapshot>(
      decoration: _buildInputDecoration(label, null),
      value: selectedValue,
      hint: Text('Pilih $label *'),
      isExpanded: true,
      items: items.map((DocumentSnapshot doc) {
        final data = doc.data() as Map<String, dynamic>?;
        final displayText =
            data?[displayField]?.toString() ?? 'Error: Data null';
        return DropdownMenuItem<DocumentSnapshot>(
            value: doc, child: Text(displayText));
      }).toList(),
      onChanged: onChanged,
      validator: (value) => value == null ? '$label wajib diisi' : null,
    );
  }

  Widget _buildDropdownFromMaps(
      String label,
      List<Map<String, dynamic>> items,
      Map<String, dynamic>? selectedValue,
      String displayField,
      ValueChanged<Map<String, dynamic>?> onChanged) {
    return DropdownButtonFormField<Map<String, dynamic>>(
      decoration: _buildInputDecoration(label, null),
      value: selectedValue,
      hint: Text('Pilih $label *'),
      isExpanded: true,
      items: items.map((Map<String, dynamic> item) {
        final text = item[displayField]?.toString() ?? 'Error';
        return DropdownMenuItem<Map<String, dynamic>>(
            value: item,
            child: Text(text, overflow: TextOverflow.ellipsis));
      }).toList(),
      onChanged: onChanged,
      validator: (value) => value == null ? '$label wajib diisi' : null,
    );
  }

  InputDecoration _buildInputDecoration(String label, IconData? suffixIcon) {
    return InputDecoration(
      labelText: '$label *',
      suffixIcon:
          suffixIcon != null ? Icon(suffixIcon, color: colorAccent) : null,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorAccent)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: colorPrimary, width: 2)),
    );
  }

  int _compareNumericString(String a, String b) {
    RegExp regex = RegExp(r'(\d+)');
    var aMatch = regex.firstMatch(a);
    var bMatch = regex.firstMatch(b);
    if (aMatch != null && bMatch != null) {
      String aTextPart = a.substring(0, aMatch.start);
      String bTextPart = b.substring(0, bMatch.start);
      int aNumPart = int.tryParse(aMatch.group(0)!) ?? 0;
      int bNumPart = int.tryParse(bMatch.group(0)!) ?? 0;
      int textComparison = aTextPart.compareTo(bTextPart);
      if (textComparison != 0) {
        return textComparison;
      }
      return aNumPart.compareTo(bNumPart);
    }
    return a.compareTo(b);
  }
}