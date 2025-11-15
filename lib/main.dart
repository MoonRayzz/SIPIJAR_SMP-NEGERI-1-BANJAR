import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:sipijar/frontend/home_page.dart';
import 'package:sipijar/frontend/app_colors.dart'; // <-- Import untuk warna tema
import 'package:intl/date_symbol_data_local.dart'; // <-- Import untuk format tanggal

void main() async {
  // Pastikan semua binding siap sebelum menjalankan kode
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Inisialisasi data lokalisasi untuk Bahasa Indonesia ('id_ID')
  await initializeDateFormatting('id_ID', null);

  // Menjalankan aplikasi
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SIPIJAR',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        // Menggunakan warna utama aplikasi kita untuk tema
        colorScheme: ColorScheme.fromSeed(seedColor: colorPrimary),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}