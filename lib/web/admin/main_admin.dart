// File: lib/web/admin/main_admin.dart
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sipijar/firebase_options.dart';
import 'package:sipijar/web/app_colors.dart'; 
import 'web_dashboard_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // OPTIMASI: Konfigurasi Cache Firestore Web (IndexedDB)
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true, // Cache lokal aktif
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED, // Tidak membatasi ukuran cache
  );

  await initializeDateFormatting('id_ID', null);

  runApp(const WebAdminApp());
}

class WebAdminApp extends StatelessWidget {
  const WebAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SIPIJAR Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: colorBackground,
        primaryColor: colorPrimary,
        colorScheme: ColorScheme.fromSeed(
          seedColor: colorPrimary,
          surface: colorSurfaceContainerLowest, 
          error: colorError,
        ),
        useMaterial3: true,
        fontFamily: 'Inter', // Pastikan font ini terdaftar di pubspec.yaml
      ),
      home: const WebDashboardPage(),
    );
  }
}