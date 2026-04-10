// File: lib/frontend/management_page.dart
// VERSI 3.2 - Menambahkan menu Ganti PIN

import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'package:sipijar/frontend/crud/manajemen_data_pelanggaran/management_pelanggaran.dart';
import 'crud/teacher_management_page.dart';
// import 'crud/image_management_page.dart';
import 'crud/regulation_management_page.dart';
import 'crud/master_data/class_master_page.dart';
import 'crud/master_data/student_master_page.dart';
import 'crud/master_data/promote_students_page.dart';
import 'crud/settings/change_pin_page.dart'; 


class ManagementPage extends StatelessWidget {
  const ManagementPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('Manajemen Data', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: colorPrimary,
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 100.0), // Padding bawah sudah ada
        children: [
          _buildManagementTile(
            context: context,
            icon: Icons.gavel_rounded,
            title: 'Manajemen Data Pelanggaran',
            subtitle: 'Tambah, lihat, ubah, atau hapus data pelanggaran.',
            page: const ManajemenPelanggaranPage(),
          ),
          _buildManagementTile(
            context: context,
            icon: Icons.person_search_rounded,
            title: 'Manajemen Data Guru',
            subtitle: 'Kelola data semua guru yang terdaftar.',
            page: const TeacherManagementPage(),
          ),
          _buildManagementTile(
            context: context,
            icon: Icons.class_outlined,
            title: 'Manajemen Master Kelas',
            subtitle: 'Kelola data kelas dan wali kelas.',
            page: const ClassMasterPage(),
          ),
          _buildManagementTile(
            context: context,
            icon: Icons.school_rounded,
            title: 'Manajemen Master Siswa',
            subtitle: 'Kelola data siswa di semua kelas.',
            page: const StudentMasterPage(),
          ),
          _buildManagementTile(
            context: context,
            icon: Icons.move_up_rounded,
            title: 'Promosi / Pindah Kelas Siswa',
            subtitle: 'Pindahkan siswa dari satu kelas ke kelas lain.',
            page: const PromoteStudentsPage(),
          ),
          _buildManagementTile(
            context: context,
            icon: Icons.rule_folder_rounded,
            title: 'Manajemen Data Peraturan',
            subtitle: 'Kelola semua peraturan sekolah yang berlaku.',
            page: const RegulationManagementPage(),
          ),
          // _buildManagementTile(
          //   context: context,
          //   icon: Icons.image_search_rounded,
          //   title: 'Manajemen Data Gambar',
          //   subtitle: 'Lihat atau hapus gambar bukti yang diunggah.',
          //   page: const ImageManagementPage(),
          // ),
           _buildManagementTile(
            context: context,
            icon: Icons.upload_file_rounded,
            title: 'Impor Data Excel (Siswa & Kelas)',
            subtitle: 'Impor ulang data master dari file Excel.',
            page: const StudentMasterPage(),
          ),
          // --- MENU BARU: GANTI PIN ---
          const Divider(thickness: 1, height: 24), // Pemisah
           _buildManagementTile(
            context: context,
            icon: Icons.pin_rounded, // Ikon PIN
            title: 'Ganti PIN Keamanan',
            subtitle: 'Ubah PIN 6 digit untuk mengakses menu manajemen.',
            page: const ChangePinPage(), // <-- Halaman BARU (akan error sementara)
          ),
        ],
      ),
    );
  }

  // Widget helper tidak diubah
  Widget _buildManagementTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget page,
  }) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: Icon(icon, size: 40, color: colorPrimary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.black54)),
        trailing: const Icon(Icons.chevron_right_rounded, color: colorAccent),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => page),
          );
        },
      ),
    );
  }
}