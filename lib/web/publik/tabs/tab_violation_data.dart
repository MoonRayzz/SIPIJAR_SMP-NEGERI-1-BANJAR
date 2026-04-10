// File: lib/web/publik/tabs/tab_violation_data.dart
// VERSI 4.0 (OFFLINE-FIRST + SKELETON LOADER)
// Fitur: Realtime background sync, memuat cache instan, dan animasi Skeleton.

// ignore_for_file: unnecessary_to_list_in_spreads, avoid_print, deprecated_member_use

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'package:sipijar/web/utils/skeleton_loader.dart'; // IMPORT SKELETON LOADER
import '../../utils/custom_pagination.dart'; 

class TabViolationData extends StatefulWidget {
  final String searchKeyword;

  const TabViolationData({super.key, required this.searchKeyword});

  @override
  State<TabViolationData> createState() => _TabViolationDataState();
}

class _TabViolationDataState extends State<TabViolationData> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // State Data
  List<DocumentSnapshot> _allReports = [];
  List<DocumentSnapshot> _filteredReports = [];
  List<DocumentSnapshot> _paginatedReports = [];
  
  bool _isLoading = true;
  
  // State Pagination
  int _currentPage = 1;
  int _itemsPerPage = 10;

  StreamSubscription? _reportsSub;

  @override
  void initState() {
    super.initState();
    _startRealtimeSync();
  }

  @override
  void dispose() {
    _reportsSub?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(TabViolationData oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Jika user ngetik di search bar, otomatis update filter
    if (widget.searchKeyword != oldWidget.searchKeyword) {
      _applyFilter();
    }
  }

  // --- 1. INSTANT FETCH DENGAN STREAM CACHE ---
  void _startRealtimeSync() {
    _reportsSub = _firestore
        .collection('violation_reports')
        .orderBy('violationDate', descending: true)
        .snapshots(includeMetadataChanges: true)
        .listen((snapshot) {
      if (mounted) {
        setState(() {
          _allReports = snapshot.docs;
          _applyFilter(); // Terapkan ulang filter jika ada data baru
          _isLoading = false; // Langsung false saat data (bahkan cache) pertama kali terbaca
        });
      }
    });
  }

  // --- 2. FILTER CLIENT SIDE (LOGIKA TETAP) ---
  void _applyFilter() {
    final keyword = widget.searchKeyword.toLowerCase();
    setState(() {
      if (keyword.isEmpty) {
        _filteredReports = List.from(_allReports);
      } else {
        _filteredReports = _allReports.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final sName = (data['studentName'] ?? '').toString().toLowerCase();
          final sClass = (data['className'] ?? '').toString().toLowerCase();
          final sDesc = (data['violationDescription'] ?? '').toString().toLowerCase();
          
          return sName.contains(keyword) || 
                 sClass.contains(keyword) || 
                 sDesc.contains(keyword);
        }).toList();
      }
      _updatePagination();
    });
  }

  // --- 3. PAGINATE (LOGIKA TETAP) ---
  void _updatePagination() {
    // Keamanan jika filter membuat data jadi sedikit
    int maxPages = (_filteredReports.length / _itemsPerPage).ceil();
    if (_currentPage > maxPages && maxPages > 0) _currentPage = maxPages;
    if (_currentPage < 1) _currentPage = 1;

    final int startIndex = (_currentPage - 1) * _itemsPerPage;
    final int endIndex = (startIndex + _itemsPerPage).clamp(0, _filteredReports.length);
    
    if (startIndex >= _filteredReports.length) {
      _paginatedReports = [];
    } else {
      _paginatedReports = _filteredReports.sublist(startIndex, endIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isMobile = MediaQuery.of(context).size.width < 600;

    // JIKA LOADING, TAMPILKAN SKELETON
    if (_isLoading) {
      return Column(
        children: [
          Expanded(child: _buildSkeletonList()),
        ],
      );
    }

    if (_filteredReports.isEmpty) {
      return _buildEmptyState("Data tidak ditemukan.");
    }

    // Grouping data yang sudah dipaginate
    Map<String, List<DocumentSnapshot>> groupedData = {};
    for (var doc in _paginatedReports) {
      final data = doc.data() as Map<String, dynamic>;
      final Timestamp? timestamp = data['violationDate'];
      if (timestamp != null) {
        String monthKey = DateFormat('MMMM yyyy', 'id_ID').format(timestamp.toDate());
        if (!groupedData.containsKey(monthKey)) groupedData[monthKey] = [];
        groupedData[monthKey]!.add(doc);
      }
    }

    return Column(
      children: [
        // --- LIST VIEW ---
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: groupedData.keys.length,
            itemBuilder: (context, index) {
              String monthKey = groupedData.keys.elementAt(index);
              List<DocumentSnapshot> reports = groupedData[monthKey]!;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Bulan
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 8, left: 4),
                    child: Row(
                      children: [
                        Icon(Icons.calendar_month, size: 16, color: Colors.grey[600]),
                        const SizedBox(width: 8),
                        Text(
                          monthKey.toUpperCase(),
                          style: TextStyle(
                            color: Colors.grey[700],
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.0,
                            fontSize: isMobile ? 12 : 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Daftar Card Laporan
                  ...reports.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final date = (data['violationDate'] as Timestamp).toDate();
                    final dayStr = DateFormat('dd', 'id_ID').format(date);
                    final dayName = DateFormat('EEE', 'id_ID').format(date);
                    final int points = (data['violationPoints'] as num?)?.toInt() ?? 0;

                    Color indicatorColor = Colors.green; 
                    if (points >= 10) indicatorColor = Colors.orange; 
                    if (points >= 25) indicatorColor = colorError; 

                    return Card(
                      elevation: 2, 
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      clipBehavior: Clip.antiAlias, 
                      child: IntrinsicHeight( 
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. INDIKATOR WARNA (STRIP KIRI)
                            Container(width: 6, color: indicatorColor),

                            // 2. KONTEN KARTU
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // A. KOTAK TANGGAL
                                    Container(
                                      width: isMobile ? 50 : 60,
                                      padding: const EdgeInsets.symmetric(vertical: 8),
                                      decoration: BoxDecoration(
                                        color: Colors.grey[50],
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.grey.shade200)
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(dayStr, style: TextStyle(fontSize: isMobile ? 18 : 22, fontWeight: FontWeight.w900, color: Colors.black87)),
                                          Text(dayName.toUpperCase(), style: TextStyle(fontSize: isMobile ? 10 : 11, color: Colors.grey[600], fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    
                                    // B. INFORMASI SISWA
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            data['studentName'] ?? 'Siswa', 
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: isMobile ? 15 : 17, color: Colors.black87)
                                          ),
                                          const SizedBox(height: 6),
                                          
                                          // Badge Kelas & Pelanggaran
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: colorPrimary.withValues(alpha: 0.1), 
                                                  borderRadius: BorderRadius.circular(6)
                                                ),
                                                child: Text("Kelas ${data['className']}", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: colorPrimary)),
                                              ),
                                              Text(
                                                data['violationDescription'] ?? '-', 
                                                style: TextStyle(color: Colors.grey[800], fontSize: 13, height: 1.4)
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),

                                    const SizedBox(width: 12),

                                    // C. POIN (Lingkaran)
                                    Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: indicatorColor.withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(color: indicatorColor.withValues(alpha: 0.3)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.add, size: 10, color: Colors.black54),
                                              Text(
                                                '$points', 
                                                style: TextStyle(color: indicatorColor, fontWeight: FontWeight.w900, fontSize: isMobile ? 12 : 14)
                                              ),
                                              const SizedBox(width: 2),
                                              Text("Poin", style: TextStyle(fontSize: 10, color: indicatorColor))
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ],
              );
            },
          ),
        ),

        // --- PAGINATION CONTROLS ---
        if (_filteredReports.isNotEmpty)
          CustomPagination(
            totalItems: _filteredReports.length,
            itemsPerPage: _itemsPerPage,
            currentPage: _currentPage,
            onPageChanged: (newPage) {
              setState(() {
                _currentPage = newPage;
                _updatePagination();
              });
            },
            onItemsPerPageChanged: (newLimit) {
              setState(() {
                _itemsPerPage = newLimit;
                _currentPage = 1;
                _updatePagination();
              });
            },
          ),
      ],
    );
  }

  // --- WIDGET SKELETON LIST ---
  Widget _buildSkeletonList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 5, // Tampilkan 5 skeleton baris
      itemBuilder: (context, index) {
        return Card(
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SkeletonUI(width: 6, height: 60, borderRadius: BorderRadius.all(Radius.circular(4))),
                const SizedBox(width: 12),
                const SkeletonUI(width: 60, height: 60, borderRadius: BorderRadius.all(Radius.circular(8))),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonUI(width: 150, height: 18),
                      SizedBox(height: 8),
                      SkeletonUI(width: 80, height: 14),
                      SizedBox(height: 8),
                      SkeletonUI(width: double.infinity, height: 12),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const SkeletonUI(width: 50, height: 24, borderRadius: BorderRadius.all(Radius.circular(12))),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(String msg) {
    return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(Icons.search_off, size: 60, color: Colors.grey[300]),
      const SizedBox(height: 16),
      Text(msg, style: TextStyle(color: Colors.grey[600], fontSize: 16))
    ]));
  }
}