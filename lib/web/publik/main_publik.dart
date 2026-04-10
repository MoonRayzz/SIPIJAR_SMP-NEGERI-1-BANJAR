// File: lib/web/publik/main_publik.dart
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sipijar/firebase_options.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'publik_home_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  await initializeDateFormatting('id_ID', null);

  runApp(const PublikApp());
}

class PublikApp extends StatelessWidget {
  const PublikApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Portal SIPIJAR',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: colorPrimary,
        colorScheme: ColorScheme.fromSeed(
          seedColor: colorPrimary,
          surface: colorBackground, // Disesuaikan dengan Material 3
        ),
        useMaterial3: true,
        fontFamily: 'Nunito',
      ),
      // PERBAIKAN: GlobalLoader.init dihapus karena kita pakai Skeleton
      home: const PublikHomePage(),
    );
  }
}