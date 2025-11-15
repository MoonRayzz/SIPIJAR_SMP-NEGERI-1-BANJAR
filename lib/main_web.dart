import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:sipijar/frontend/web/web_dashboard_page.dart';
import 'firebase_options.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await initializeDateFormatting('id_ID', null);
  runApp(const MyAppWeb());
}

class MyAppWeb extends StatelessWidget {
  const MyAppWeb({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SIPIJAR - Rekapitulasi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: colorPrimary),
        useMaterial3: true,
      ),
      // Halaman utama untuk web adalah WebDashboardPage
      home: const WebDashboardPage(),
    );
  }
}