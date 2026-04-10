import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart'; // Sesuaikan path

class CustomPagination extends StatelessWidget {
  final int totalItems;
  final int itemsPerPage;
  final int currentPage;
  final Function(int) onPageChanged;
  final Function(int) onItemsPerPageChanged;

  const CustomPagination({
    super.key,
    required this.totalItems,
    required this.itemsPerPage,
    required this.currentPage,
    required this.onPageChanged,
    required this.onItemsPerPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (totalItems == 0) return const SizedBox.shrink();

    final int totalPages = (totalItems / itemsPerPage).ceil();
    final int startItem = (currentPage - 1) * itemsPerPage + 1;
    final int endItem = (currentPage * itemsPerPage).clamp(0, totalItems);

    // Responsive check
    bool isMobile = MediaQuery.of(context).size.width < 600;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 16,
        children: [
          // 1. INFO TEXT (Results: 1 - 10 of 96)
          Text(
            "Menampilkan $startItem - $endItem dari $totalItems data",
            style: TextStyle(color: Colors.grey[700], fontSize: 13),
          ),

          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 2. ITEMS PER PAGE DROPDOWN
              if (!isMobile) ...[
                const Text("Baris per hal: ", style: TextStyle(fontSize: 13)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: DropdownButton<int>(
                    value: itemsPerPage,
                    isDense: true,
                    underline: const SizedBox(),
                    items: [5, 10, 25, 50].map((e) => DropdownMenuItem(value: e, child: Text("$e"))).toList(),
                    onChanged: (val) {
                      if (val != null) onItemsPerPageChanged(val);
                    },
                  ),
                ),
                const SizedBox(width: 16),
              ],

              // 3. PAGINATION BUTTONS (< 1 2 3 >)
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Tombol Prev
                    _PageBtn(
                      icon: Icons.chevron_left, 
                      onTap: currentPage > 1 ? () => onPageChanged(currentPage - 1) : null,
                    ),
                    
                    // Logic Nomer Halaman (Simple: Tampilkan Current, First, Last)
                    if (totalPages <= 5)
                      ...List.generate(totalPages, (i) => _PageNumber(
                        page: i + 1, 
                        isActive: currentPage == i + 1,
                        onTap: () => onPageChanged(i + 1),
                      ))
                    else ...[
                      // Logika jika halaman banyak (1 ... 4 5 6 ... 10)
                      if (currentPage > 2) _PageNumber(page: 1, isActive: false, onTap: () => onPageChanged(1)),
                      if (currentPage > 3) const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text("...")),
                      
                      _PageNumber(page: currentPage, isActive: true, onTap: () {}),
                      
                      if (currentPage < totalPages - 2) const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text("...")),
                      if (currentPage < totalPages) _PageNumber(page: totalPages, isActive: false, onTap: () => onPageChanged(totalPages)),
                    ],

                    // Tombol Next
                    _PageBtn(
                      icon: Icons.chevron_right, 
                      onTap: currentPage < totalPages ? () => onPageChanged(currentPage + 1) : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PageBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _PageBtn({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        color: onTap == null ? Colors.grey.shade100 : Colors.transparent,
        child: Icon(icon, size: 20, color: onTap == null ? Colors.grey : Colors.black87),
      ),
    );
  }
}

class _PageNumber extends StatelessWidget {
  final int page;
  final bool isActive;
  final VoidCallback onTap;
  const _PageNumber({required this.page, required this.isActive, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        color: isActive ? colorPrimary : Colors.transparent,
        child: Text(
          "$page", 
          style: TextStyle(
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            color: isActive ? Colors.white : Colors.black87
          ),
        ),
      ),
    );
  }
}