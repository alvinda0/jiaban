
import 'package:flutter/material.dart';

class MenuItem {
  final String id;
  final String label;
  final IconData icon;
  final String? path;
  final List<MenuItem>? submenu;
  final List<String>? roles;

  MenuItem({
    required this.id,
    required this.label,
    required this.icon,
    this.path,
    this.submenu,
    this.roles,
  });
}

// Role yang mendapatkan akses ke seluruh menu
const List<String> fullAccessRoles = [
  'Owner',
  'Admin',
  'Superuser',
];

final List<MenuItem> menuItems = [
  // BUAT PESANAN
  MenuItem(
    id: 'buat_pesanan',
    label: 'Buat Pesanan',
    icon: Icons.add_shopping_cart,
    path: '/buat-pesanan',
    roles: [
      'Owner',
      'Admin',
      'Captain',
      'Waiter',
      'Superuser',
    ],
  ),

  // MEJA
  MenuItem(
    id: 'meja',
    label: 'Meja',
    icon: Icons.table_bar,
    path: '/operasional/meja',
    roles: [
      'Owner',
      'Admin',
      'Captain',
      'Waiter',
      'Superuser',
    ],
  ),

  // PESANAN
  MenuItem(
    id: 'pesanan',
    label: 'Pesanan',
    icon: Icons.shopping_cart,
    path: '/operasional/pesanan',
    roles: [
      'Owner',
      'Admin',
      'Captain',
      'Waiter',
      'Superuser',
    ],
  ),

  // PROMO
  MenuItem(
    id: 'promo',
    label: 'Promo',
    icon: Icons.percent,
    path: '/operasional/promo',
    roles: [
      'Owner',
      'Admin',
      'Captain',
      'Waiter',
      'Superuser',
    ],
  ),

  // PRODUK
  MenuItem(
    id: 'menu',
    label: 'Produk',
    icon: Icons.layers,
    path: '/produk-inventori/produk',
    roles: [
      'Owner',
      'Admin',
      'Captain',
      'Waiter',
      'Superuser',
    ],
  ),

  // KATEGORI
  MenuItem(
    id: 'kategori',
    label: 'Kategori',
    icon: Icons.category,
    path: '/produk-inventori/kategori',
    roles: [
      'Owner',
      'Admin',
      'Captain',
      'Waiter',
      'Superuser',
    ],
  ),

  // STOK PRODUK
  MenuItem(
    id: 'stock_products',
    label: 'Stok Produk',
    icon: Icons.inventory,
    path: '/produk-inventori/stock-products',
    roles: [
      'Owner',
      'Admin',
      'Captain',
      'Waiter',
      'Superuser',
    ],
  ),

  // PAJAK
  MenuItem(
    id: 'pajak',
    label: 'Aturan Pajak',
    icon: Icons.receipt_long,
    path: '/pengaturan/pajak',
    roles: [
      'Owner',
      'Admin',
      'Superuser',
    ],
  ),

  // PRINTER
  MenuItem(
    id: 'printer',
    label: 'Printer',
    icon: Icons.print,
    path: '/printer',
    roles: [
      'Captain',
      'Admin',
      'Superuser',
    ],
  ),

  // PIN
  MenuItem(
    id: 'pin',
    label: 'PIN',
    icon: Icons.lock,
    path: '/pin',
    roles: [
      'Captain',
      'Superuser',
    ],
  ),
];

// Cek apakah user memiliki akses penuh
bool hasFullAccess(String? userRole) {
  if (userRole == null || userRole.isEmpty) {
    return false;
  }

  final role = userRole.toLowerCase();

  return fullAccessRoles.any(
    (adminRole) => role.contains(adminRole.toLowerCase()),
  );
}

// Cek akses menu berdasarkan role
List<MenuItem> getFilteredMenuItems(String? userRole) {
  if (userRole == null || userRole.isEmpty) {
    return [];
  }


  if (hasFullAccess(userRole)) {
    return menuItems;
  }

  return menuItems.where((item) {
    if (item.roles == null) {
      return true;
    }

    final hasAccess = item.roles!.any(
      (role) => userRole.toLowerCase().contains(
        role.toLowerCase(),
      ),
    );

    return hasAccess;
  }).map((item) {
    // Filter submenu berdasarkan role
    if (item.submenu != null && item.submenu!.isNotEmpty) {
      final filteredSubmenu = item.submenu!.where((subItem) {
        if (subItem.roles == null) {
          return true;
        }

        return subItem.roles!.any(
          (role) => userRole.toLowerCase().contains(
            role.toLowerCase(),
          ),
        );
      }).toList();

      return MenuItem(
        id: item.id,
        label: item.label,
        icon: item.icon,
        path: item.path,
        roles: item.roles,
        submenu: filteredSubmenu.isEmpty ? null : filteredSubmenu,
      );
    }

    return item;
  }).toList();
}

// Cek apakah user memiliki akses ke path tertentu
bool hasAccessToPath(String path, String? userRole) {
  if (userRole == null || userRole.isEmpty) {
    return false;
  }

  // Role akses penuh dapat membuka seluruh path
  if (hasFullAccess(userRole)) {
    return true;
  }

  for (var item in menuItems) {
    // Cek main menu
    if (item.path == path) {
      if (item.roles == null) {
        return true;
      }

      return item.roles!.any(
        (role) => userRole.toLowerCase().contains(
          role.toLowerCase(),
        ),
      );
    }

    // Cek submenu
    if (item.submenu != null) {
      for (var subItem in item.submenu!) {
        if (subItem.path == path) {
          if (subItem.roles == null) {
            return true;
          }

          return subItem.roles!.any(
            (role) => userRole.toLowerCase().contains(
              role.toLowerCase(),
            ),
          );
        }
      }
    }
  }

  return false;
}
