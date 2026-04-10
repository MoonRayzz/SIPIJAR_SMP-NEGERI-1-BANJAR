import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart'; // Sesuaikan path

class FooterAdmin extends StatelessWidget {
  const FooterAdmin({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween, // Kiri-Kanan
        children: [
          const Text(
            "© 2025 SIPIJAR - Sistem Informasi Pelanggaran Pelajar",
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
          Row(
            children: const [
              Text("Versi 2.0.0", style: TextStyle(color: Colors.grey, fontSize: 12)),
              SizedBox(width: 20),
              Text("Made with ❤️ | AM UNDIKSHA 2025", style: TextStyle(color: colorPrimary, fontWeight: FontWeight.bold, fontSize: 12)),
            ],
          )
        ],
      ),
    );
  }
}