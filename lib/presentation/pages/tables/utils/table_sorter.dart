/// Helper class untuk sort dan group tables berdasarkan tipe dan urutan sesuai lantai
class TableSorter {
  /// Sort tables sesuai struktur lantai yang diminta
  /// Urutan: Lantai 1 (Main Area, Takeaway), Lantai 2 (VIP, Premium), Club 21
  static List<T> sortTablesByFloor<T>(
    List<T> tables,
    String Function(T) getTableNumber,
  ) {
    final sorted = List<T>.from(tables);
    sorted.sort((a, b) {
      final aNum = getTableNumber(a).toUpperCase();
      final bNum = getTableNumber(b).toUpperCase();
      return _getTableSortOrder(aNum).compareTo(_getTableSortOrder(bNum));
    });
    return sorted;
  }

  /// Get sort order untuk setiap meja - sesuai urutan yang diminta
  /// Urutan: Lantai 1 Main (A1-A17), Lantai 1 Takeaway (TA), Lantai 2 VIP, Lantai 2 Premium (B), Club 21
  static int _getTableSortOrder(String tableNumber) {
    // Normalize table number untuk matching (remove spaces)
    final normalized = tableNumber.replaceAll(' ', '').toUpperCase();

    final order = <String, int>{
      // Lantai 1 Main Area (A1-A17) - Orders 1-14
      'A1': 1,
      'A2': 2,
      'A3': 3,
      'A5': 5,
      'A6': 6,
      'A7': 7,
      'A8': 8,
      'A9': 9,
      'A10': 10,
      'A11': 11,
      'A12': 12,
      'A15': 15,
      'A16': 16,
      'A17': 17,
      // Lantai 1 Takeaway (TA1-TA5) - Orders 20-24
      'TA1': 20,
      'TA2': 21,
      'TA3': 22,
      'TA5': 24,
      // Lantai 2 VIP (VIP1-VIP3) - Orders 30-32
      'VIP1': 30,
      'VIP2': 31,
      'VIP3': 32,
      // Lantai 2 Premium (B666-B999) - Orders 40-42
      'B666': 40,
      'B777': 41,
      'B999': 42,
      // Club 21 (CLUB21(1-3)) - Orders 50-52
      'CLUB21(1)': 50,
      'CLUB21(2)': 51,
      'CLUB21(3)': 52,
    };

    // Try exact match first
    if (order.containsKey(normalized)) {
      return order[normalized]!;
    }

    // Fallback: sort by prefix dan suffix untuk dynamic matching
    if (normalized.startsWith('A') && !normalized.startsWith('TA')) {
      // A series - extract number untuk proper numeric sort
      final numStr = normalized.replaceFirst('A', '');
      final num = int.tryParse(numStr) ?? 999;

      // Map ke order: A1=1, A2=2, A3=3, A5=5, ... A17=17
      // Gunakan nilai langsung jika ada di range 1-17, else 999
      if (num >= 1 && num <= 17) {
        return num;
      }
      return 999;
    }

    if (normalized.startsWith('TA')) {
      // TA series: TA1=20, TA2=21, TA3=22, TA5=24
      final numStr = normalized.replaceFirst('TA', '');
      final num = int.tryParse(numStr) ?? 999;
      final taOrder = {1: 20, 2: 21, 3: 22, 5: 24};
      return taOrder[num] ?? 20;
    }

    if (normalized.startsWith('VIP')) {
      // VIP series: VIP1=30, VIP2=31, VIP3=32
      final numStr = normalized.replaceFirst('VIP', '');
      final num = int.tryParse(numStr) ?? 999;
      final vipOrder = {1: 30, 2: 31, 3: 32};
      return vipOrder[num] ?? 30;
    }

    if (normalized.startsWith('B')) {
      // B series: B666=40, B777=41, B999=42
      final numStr = normalized.replaceFirst('B', '');
      final bOrder = {'666': 40, '777': 41, '999': 42};
      return bOrder[numStr] ?? 40;
    }

    if (normalized.startsWith('CLUB')) {
      // Club 21 series: CLUB21(1)=50, CLUB21(2)=51, CLUB21(3)=52
      final match = RegExp(r'CLUB21\s*\((\d+)\)').firstMatch(normalized);
      if (match != null) {
        final num = int.tryParse(match.group(1)!) ?? 1;
        final clubOrder = {1: 50, 2: 51, 3: 52};
        return clubOrder[num] ?? 50;
      }
      return 50;
    }

    return 999;
  }
}
