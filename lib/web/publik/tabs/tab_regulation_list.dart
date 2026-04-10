// File: lib/web/publik/tabs/tab_regulation_list.dart
// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';

class TabRegulationList extends StatelessWidget {
  final String searchKeyword;

  const TabRegulationList({super.key, required this.searchKeyword});

  @override
  Widget build(BuildContext context) {
    // Deteksi ukuran layar untuk responsivitas
    bool isMobile = MediaQuery.of(context).size.width < 600;

    return StreamBuilder<QuerySnapshot>(
      // Mengambil data dari koleksi 'regulation_categories'
      stream: FirebaseFirestore.instance.collection('regulation_categories').snapshots(),
      builder: (context, snapshot) {
        // Tampilan Loading
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        // Tampilan jika data kosong
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text("Data Peraturan belum diinput Admin."));
        }

        // 1. PROSES GROUPING DATA
        Map<String, List<Map<String, dynamic>>> groupedRules = {};

        for (var doc in snapshot.data!.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final String categoryName = data['categoryName'] ?? 'Umum';
          final List<dynamic> rulesArray = data['rules'] ?? [];

          for (var rule in rulesArray) {
            final String desc = rule['description'] ?? '-';
            final int points = (rule['points'] ?? 0);

            // Filter Pencarian (Search)
            if (searchKeyword.isNotEmpty) {
              bool match = categoryName.toLowerCase().contains(searchKeyword) || 
                           desc.toLowerCase().contains(searchKeyword);
              if (!match) continue;
            }

            // Masukkan ke dalam Map
            if (!groupedRules.containsKey(categoryName)) {
              groupedRules[categoryName] = [];
            }
            groupedRules[categoryName]!.add({'description': desc, 'points': points});
          }
        }

        // Jika hasil filter kosong
        if (groupedRules.isEmpty) {
          return const Center(child: Text("Peraturan tidak ditemukan."));
        }

        // 2. TAMPILAN LIST (UI)
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: groupedRules.keys.length,
          itemBuilder: (context, index) {
            // Urutkan Nama Kategori secara Alfabet
            List<String> sortedKeys = groupedRules.keys.toList()..sort();
            String category = sortedKeys[index];
            
            List<Map<String, dynamic>> rules = groupedRules[category]!;
            
            // Urutkan aturan di dalam kategori berdasarkan Poin (Kecil ke Besar)
            rules.sort((a, b) => (a['points'] as int).compareTo(b['points'] as int));

            return Card(
              elevation: 2,
              margin: const EdgeInsets.only(bottom: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  initiallyExpanded: true, // Default terbuka agar mudah dibaca
                  
                  // Padding judul yang responsif
                  tilePadding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16, vertical: 4),
                  backgroundColor: Colors.white,
                  collapsedBackgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  
                  // BAGIAN KIRI (JUMLAH ATURAN)
                  leading: CircleAvatar(
                    backgroundColor: colorPrimary.withOpacity(0.1),
                    radius: isMobile ? 18 : 20,
                    // Menampilkan JUMLAH ATURAN, bukan Ikon
                    child: Text(
                      "${rules.length}", 
                      style: TextStyle(
                        color: colorPrimary, 
                        fontWeight: FontWeight.bold, 
                        fontSize: isMobile ? 14 : 16
                      ),
                    ),
                  ),
                  
                  // JUDUL KATEGORI
                  title: Text(
                    category.toUpperCase(), 
                    style: TextStyle(
                      fontWeight: FontWeight.bold, 
                      fontSize: isMobile ? 14 : 16, 
                      color: colorPrimary
                    )
                  ),
                  
                  // ISI DATA ATURAN
                  children: rules.map((rule) {
                    final int points = rule['points'];
                    
                    return Container(
                      decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.grey.shade100))),
                      child: ListTile(
                        dense: isMobile, // Padatkan list jika di HP
                        contentPadding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 0),
                        title: Text(
                          rule['description'], 
                          style: TextStyle(fontSize: isMobile ? 13 : 14, fontWeight: FontWeight.w500)
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: points >= 20 ? Colors.red : Colors.grey[200],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            "$points Poin",
                            style: TextStyle(
                              color: points >= 20 ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.bold, fontSize: isMobile ? 11 : 12
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            );
          },
        );
      },
    );
  }
}