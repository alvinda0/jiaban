class AppRoutes {
  static const String createOrder = '/buat-pesanan';

  // Operasional
  static const String tables = '/operasional/meja';
  static const String orders = '/operasional/pesanan';
  static const String promos = '/operasional/promo';
  static const String salesReport = '/operasional/laporan-penjualan';

  // Produk & Inventori
  static const String products = '/produk-inventori/produk';
  static const String categories = '/produk-inventori/kategori';
  static const String stockProducts = '/produk-inventori/stock-products';

  // Pengaturan
  static const String taxes = '/pengaturan/pajak';
  static const String printer = '/printer';
  static const String bluetoothPrinter = '/bluetooth-printer';
  static const String pin = '/pin';

  static String getTitle(String route) {
    final titles = {
      createOrder: 'Buat Pesanan',
      // Operasional
      tables: 'Meja',
      orders: 'Pesanan',
      promos: 'Promo',
      salesReport: 'Laporan Penjualan',
      // Produk & Inventori
      products: 'Produk',
      categories: 'Kategori',
      stockProducts: 'Stock Products',
      // Pengaturan
      taxes: 'Aturan Pajak',
      printer: 'Printer LAN',
      bluetoothPrinter: 'Printer Bluetooth',
      pin: 'PIN Pembatalan',
    };
    return titles[route] ?? 'POS System';
  }
}
