// File: lib/web/admin/components/footer_admin.dart
import 'package:flutter/material.dart';
import 'package:sipijar/web/app_colors.dart'; // Menggunakan warna khusus web

class FooterAdmin extends StatelessWidget {
  const FooterAdmin({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 32), 
      decoration: const BoxDecoration(
        color: colorSurfaceContainerLowest,
        border: Border(top: BorderSide(color: colorOutlineVariant, width: 0.5)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween, 
        children: [
          const Text(
            "© 2025 SIPIJAR - Sistem Informasi Pelanggaran Pelajar",
            style: TextStyle(color: colorOutline, fontSize: 12),
          ),
          Row(
            children: const [
              Text("Versi 3.0.0", style: TextStyle(color: colorOutline, fontSize: 12)),
              SizedBox(width: 20),
              Text("Made with ❤️ | AM UNDIKSHA 2025", style: TextStyle(color: colorPrimary, fontWeight: FontWeight.bold, fontSize: 12)),
            ],
          )
        ],
      ),
    );
  }
}