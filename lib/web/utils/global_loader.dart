// File: lib/frontend/utils/global_loader.dart

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

class GlobalLoader {
  // Notifier untuk mengontrol status loading (Tampil/Sembunyi)
  static final ValueNotifier<bool> _isLoading = ValueNotifier(false);

  // Fungsi untuk menampilkan loading
  static void show() {
    _isLoading.value = true;
  }

  // Fungsi untuk menyembunyikan loading
  static void hide() {
    _isLoading.value = false;
  }

  // Widget Wrapper yang akan dipasang di MaterialApp
  static Widget init(BuildContext context, Widget? child) {
    return Stack(
      children: [
        // 1. Halaman Aplikasi Utama (Child)
        if (child != null) child,

        // 2. Overlay Loading (Muncul di atas aplikasi)
        ValueListenableBuilder<bool>(
          valueListenable: _isLoading,
          builder: (context, isLoading, _) {
            if (!isLoading) return const SizedBox.shrink();

            return Container(
              // Background semi-transparan hitam/putih agar fokus ke loader
              color: Colors.black.withOpacity(0.5), 
              width: double.infinity,
              height: double.infinity,
              child: Center(
                child: SizedBox(
                  width: 150, // Sesuaikan ukuran animasi
                  height: 150,
                  child: Lottie.asset(
                    'assets/animations/LOADING.json',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}