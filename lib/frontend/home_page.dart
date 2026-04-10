// File: lib/frontend/home_page.dart
// VERSI 4.5 (FINAL + UPDATE NOTIFICATION)
// Penambahan: Integrasi UpdateHelper untuk menampilkan dialog "What's New".

// ignore_for_file: avoid_print, deprecated_member_use

import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:pinput/pinput.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:circle_nav_bar/circle_nav_bar.dart';
import 'package:sipijar/frontend/untils/update_helper.dart';
import 'app_colors.dart'; // Pastikan path benar
import 'form_pelanggaran.dart';
import 'dashboard_page.dart';
import 'management_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tabIndex = 0;
  late PageController _pageController;

  final List<Widget> _pages = const [
    DashboardPage(),
    FormPelanggaran(),
    ManagementPage(),
  ];

  final defaultPinTheme = PinTheme(
    width: 56,
    height: 60,
    textStyle: const TextStyle(fontSize: 22, color: Colors.black),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: colorAccent),
    ),
  );

  @override
  void initState() {
    super.initState();
    _pageController =
        PageController(initialPage: _tabIndex.clamp(0, _pages.length - 1));

    // --- 2. TAMBAHAN: CEK UPDATE DIALOG SETELAH LAYOUT SELESAI ---
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UpdateHelper.checkAndShowDialog(context);
    });
    // -------------------------------------------------------------
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // === Utility Dialog ===
  Future<void> _showResultDialog(BuildContext context, String title,
      String message, {bool isSuccess = false}) async {
    // Gunakan root context untuk dialog yang bisa tampil di atas dialog lain
    if (!mounted) {
      return;
    }
    await showDialog(
      context: this.context, // Selalu gunakan context utama
      builder: (ctx) => AlertDialog(
        backgroundColor: colorBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              isSuccess
                  ? Icons.check_circle_outline_rounded
                  : Icons.error_outline_rounded,
              color: isSuccess ? Colors.green.shade700 : colorError,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 18))),
          ],
        ),
        content: Text(message, style: const TextStyle(fontSize: 15)),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: colorPrimary),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  String hashPin(String pin) {
    // Fungsi ini sekarang juga dipakai untuk hash Kode Otorisasi Admin
    final bytes = utf8.encode(pin);
    return sha256.convert(bytes).toString();
  }

  // --- FUNGSI HELPER BARU: Dialog Kode Otorisasi Admin ---
  Future<bool> _showAdminCodeDialog(BuildContext parentContext) async {
    final TextEditingController adminCodeController = TextEditingController();
    final GlobalKey<FormState> adminFormKey = GlobalKey<FormState>();
    bool isVerifyingAdminCode = false;

    return await showDialog<bool>(
          context: parentContext, // Gunakan context dari dialog PIN
          barrierDismissible: false,
          builder: (dialogCtx) {
            return StatefulBuilder(
              builder: (context, setDialogState) {
                return AlertDialog(
                  title: const Text('Reset PIN'),
                  content: Form(
                    key: adminFormKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                            'Hanya admin (BK) yang bisa mereset PIN. Masukkan Kode Otorisasi Admin:'),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: adminCodeController,
                          obscureText: true,
                          autofocus: true,
                          decoration: const InputDecoration(
                            labelText: 'Kode Otorisasi Admin',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Kode tidak boleh kosong';
                            }
                            return null;
                          },
                        ),
                        if (isVerifyingAdminCode)
                          const Padding(
                            padding: EdgeInsets.only(top: 16.0),
                            child: CircularProgressIndicator(),
                          ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: isVerifyingAdminCode
                          ? null
                          : () =>
                              Navigator.of(dialogCtx).pop(false), // Batal
                      child: const Text('Batal'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange),
                      onPressed: isVerifyingAdminCode
                          ? null
                          : () async {
                              if (!adminFormKey.currentState!.validate()) {
                                return;
                              }

                              setDialogState(
                                  () => isVerifyingAdminCode = true);

                              final String enteredCode =
                                  adminCodeController.text;
                              final String enteredHash = hashPin(enteredCode);

                              try {
                                final docRef = FirebaseFirestore.instance
                                    .collection('app_config')
                                    .doc('settings');
                                final doc = await docRef.get();
                                final data = doc.data();

                                final String? adminHash =
                                    data?['adminOverrideHash'];
                                final String? defaultPin =
                                    data?['defaultPinHash'];

                                if (adminHash == null || defaultPin == null) {
                                  throw Exception(
                                      'Field adminOverrideHash atau defaultPinHash tidak ditemukan di Firestore.');
                                }

                                // Bandingkan hash
                                if (enteredHash == adminHash) {
                                  // BERHASIL! Reset PIN
                                  await docRef.update(
                                      {'managementPinHash': defaultPin});
                                  if (dialogCtx.mounted) {
                                    Navigator.of(dialogCtx)
                                        .pop(true); // Kirim sinyal sukses
                                  }
                                } else {
                                  // GAGAL! Kode salah
                                  if (dialogCtx.mounted) {
                                    Navigator.of(dialogCtx)
                                        .pop(false); // Kirim sinyal gagal
                                  }
                                }
                              } catch (e) {
                                print("Error verifikasi admin code: $e");
                                // Tampilkan error SEBELUM menutup dialog
                                if (parentContext.mounted) {
                                  await _showResultDialog(
                                    parentContext, // Gunakan context utama
                                    'Error',
                                    'Gagal memverifikasi: $e',
                                  );
                                }
                                if (dialogCtx.mounted) {
                                  Navigator.of(dialogCtx)
                                      .pop(false); // Kirim sinyal gagal
                                }
                              }
                            },
                      child: const Text('Konfirmasi Reset',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ],
                );
              },
            );
          },
        ) ??
        false; // Jika dialog ditutup, anggap gagal
  }
  // --- AKHIR FUNGSI HELPER BARU ---

  // === Dialog PIN ===
  Future<bool> _showPinDialog() async {
    final pinController = TextEditingController();
    final focusNode = FocusNode();
    final formKey = GlobalKey<FormState>();
    bool isVerifying = false;

    bool isFocusRequested = false;

    final Completer<bool> completer = Completer<bool>();

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (statefulContext, setDialogState) {
            if (!isFocusRequested) {
              isFocusRequested = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (focusNode.canRequestFocus) {
                  focusNode.requestFocus();
                }
              });
            }

            // --- FUNGSI INI DIUBAH (V3.5) ---
            Future<void> handleResetPin() async {
              // Panggil dialog baru untuk minta Kode Admin
              final bool resetSuccess =
                  await _showAdminCodeDialog(dialogContext);

              if (resetSuccess) {
                // Jika sukses, tampilkan notifikasi dan tutup dialog PIN utama
                if (mounted) {
                  await _showResultDialog(
                    context, // Context utama
                    'Reset Berhasil',
                    'PIN telah direset ke default.',
                    isSuccess: true,
                  );
                }
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop(); // Tutup dialog PIN
                }
                if (!completer.isCompleted) {
                  completer.complete(false); // Anggap batal login
                }
              } else {
                // Jika gagal (kode salah atau batal)
                if (mounted) {
                  await _showResultDialog(
                    context, // Context utama
                    'Reset Gagal',
                    'Kode Otorisasi Admin salah atau dibatalkan.',
                  );
                }
                // Biarkan dialog PIN tetap terbuka
              }
            }
            // --- AKHIR PERUBAHAN ---

            return WillPopScope(
              onWillPop: () async {
                if (isVerifying) {
                  return false;
                }
                if (!completer.isCompleted) {
                  completer.complete(false);
                }
                return true;
              },
              child: AlertDialog(
                backgroundColor: colorBackground,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                title: const Center(
                    child: Text('Masukkan PIN Keamanan',
                        style: TextStyle(fontWeight: FontWeight.bold))),
                content: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Pinput(
                        controller: pinController,
                        focusNode: focusNode,
                        obscureText: true,
                        length: 6,
                        defaultPinTheme: defaultPinTheme,
                        focusedPinTheme: defaultPinTheme.copyWith(
                          decoration: defaultPinTheme.decoration!.copyWith(
                              border:
                                  Border.all(color: colorPrimary, width: 2)),
                        ),
                        submittedPinTheme: defaultPinTheme,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'PIN tidak boleh kosong';
                          }
                          if (value.length < 6) {
                            return 'PIN harus 6 digit';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: isVerifying ? null : handleResetPin,
                        child: const Text('Lupa / Reset PIN?',
                            style: TextStyle(color: colorAccent)),
                      ),
                    ],
                  ),
                ),
                actionsAlignment: MainAxisAlignment.spaceEvenly,
                actionsPadding:
                    const EdgeInsets.only(bottom: 12, left: 12, right: 12),
                actions: [
                  if (isVerifying)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12.0),
                      child: CircularProgressIndicator(),
                    )
                  else ...[
                    TextButton(
                      style: TextButton.styleFrom(
                          foregroundColor: Colors.grey.shade700),
                      onPressed: () {
                        Navigator.of(dialogContext).pop();
                        if (!completer.isCompleted) {
                          completer.complete(false);
                        }
                      },
                      child: const Text('Batal'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colorPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Masuk'),
                      onPressed: () async {
                        focusNode.unfocus();
                        if (!formKey.currentState!.validate()) {
                          return;
                        }

                        setDialogState(() => isVerifying = true);

                        final enteredPin = pinController.text.trim();
                        final enteredHash = hashPin(enteredPin);
                        bool correctPin = false;

                        try {
                          final doc = await FirebaseFirestore.instance
                              .collection('app_config')
                              .doc('settings')
                              .get();
                          final correctHash = doc.data()?['managementPinHash'];

                          if (correctHash == null) {
                            if (dialogContext.mounted) {
                              await _showResultDialog(dialogContext, 'Error',
                                  'PIN belum diset di Firestore.');
                            }
                          } else if (correctHash == enteredHash) {
                            correctPin = true;
                          } else {
                            // --- PERBAIKAN TYPO DI SINI (V3.6) ---
                            if (dialogContext.mounted) {
                              await _showResultDialog(
                                  dialogContext, // Bukan dialogSContext
                                  'PIN Salah',
                                  'PIN yang Anda masukkan salah.');
                            }
                            // --- AKHIR PERBAIKAN ---
                            pinController.clear();
                          }
                        } catch (e) {
                          if (dialogContext.mounted) {
                            await _showResultDialog(
                                dialogContext, 'Error', 'Gagal verifikasi: $e');
                          }
                        } finally {
                          if (correctPin) {
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                            if (!completer.isCompleted) {
                              completer.complete(true);
                            }
                          } else {
                            if (statefulContext.mounted) {
                              setDialogState(() => isVerifying = false);
                            }
                          }
                        }
                      },
                    ),
                  ]
                ],
              ),
            );
          },
        );
      },
    ).then((_) {
      if (!completer.isCompleted) {
        completer.complete(false);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          if (focusNode.canRequestFocus || focusNode.hasFocus) {
            focusNode.unfocus();
          }
        } catch (_) {}
        try {
          focusNode.dispose();
        } catch (_) {}
      });
    });

    return await completer.future;
  }

  // === Build UI ===
  @override
  Widget build(BuildContext context) {
    final int pageCount = _pages.length;
    final int currentValidIndex = _tabIndex.clamp(0, pageCount - 1);

    return Scaffold(
      extendBody: true,
      bottomNavigationBar: CircleNavBar(
        activeIcons: const [
          Icon(Icons.dashboard_rounded, color: colorPrimary),
          Icon(Icons.note_add_rounded, color: colorPrimary),
          Icon(Icons.manage_accounts_rounded, color: colorPrimary),
        ],
        inactiveIcons: const [
          Text("Dashboard",
              style: TextStyle(
                  color: colorAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 13)), // Teks saat non-aktif
          Text("Laporan",
              style: TextStyle(
                  color: colorAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 13)),
          Text("Manajemen",
              style: TextStyle(
                  color: colorAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 13)),
        ],
        color: Colors.white,
        height: 60,
        circleWidth: 60,
        activeIndex: currentValidIndex,
        onTap: (index) async {
          print("Navbar tapped. Index: $index");
          if (index < 0 || index >= pageCount) {
            print("Invalid index: $index");
            return;
          }

          final previousTabIndex = _tabIndex;

          if (index == 2) {
            // Management tab requires PIN
            if (_tabIndex != 2) {
              print("Management tab tapped. Showing PIN dialog...");
              final verified = await _showPinDialog();
              print("PIN Dialog closed. verified: $verified");
              if (verified && mounted) {
                // Jika terverifikasi, update state & navigasi
                setState(() => _tabIndex = index);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_pageController.hasClients) {
                    _pageController.jumpToPage(index);
                  }
                });
              } else {
                // Gagal atau batal: tetap di tab sebelumnya
                print(
                    "Verification failed/cancelled. Staying on tab $previousTabIndex");
              }
            } else {
              print("Already on Management tab (index 2). No action.");
            }
          } else {
            // Tab biasa (0 atau 1)
            if (_tabIndex != index) {
              setState(() => _tabIndex = index);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_pageController.hasClients) {
                  _pageController.jumpToPage(index);
                }
              });
            } else {
              print("Tapped on current active tab ($index). No action.");
            }
          }
        },
        padding: const EdgeInsets.only(left: 16, right: 16, bottom: 20),
        cornerRadius: const BorderRadius.all(Radius.circular(24)),
        shadowColor: colorPrimary.withOpacity(0.5),
        elevation: 10,
      ),
      body: PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        children: _pages,
      ),
    );
  }
} // Akhir State Class