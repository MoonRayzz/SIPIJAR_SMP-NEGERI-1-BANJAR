// File: lib/web/admin/main_admin.dart

import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // Import Firestore
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sipijar/firebase_options.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'package:sipijar/web/utils/global_loader.dart';
import 'web_dashboard_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // --- PERBAIKAN: CARA BARU MENGAKTIFKAN CACHE BROWSER ---
  // Menggunakan 'settings', bukan 'enablePersistence'
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );
  // ------------------------------------------------------

  await initializeDateFormatting('id_ID', null);

  runApp(const WebAdminApp());
}

class WebAdminApp extends StatelessWidget {
  const WebAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SIPIJAR - Admin Dashboard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: colorPrimary,
        colorScheme: ColorScheme.fromSeed(seedColor: colorPrimary),
        useMaterial3: true,
        fontFamily: 'Nunito',
      ),
      builder: (context, child) {       
        return GlobalLoader.init(context, child);
      },
      home: const WebDashboardPage(),
    );
  }
}