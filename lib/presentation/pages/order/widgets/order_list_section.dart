import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../data/models/product/product_response.dart';
import '../../../../data/models/promotion/promo_validation_response.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/providers/language_provider.dart';
import 'order_item_card.dart';

class CartItem {
  final Product product;
  int quantity;
  String note;
  Map<String, String>? selectedVariants; // Map of variantGroupId -> optionId

  CartItem({
    required this.product,
    this.quantity = 1,
    this.note = '',
    this.selectedVariants,
  });

  // Get variant display text
  String getVariantText() {
    if (selectedVariants == null ||
        selectedVariants!.isEmpty ||
        product.variants.isEmpty) {
      return '';
    }

    final List<String> variantTexts = [];
    for (var group in product.variants) {
      final optionId = selectedVariants![group.id];
      if (optionId != null) {
        final option = group.options.firstWhere(
          (o) => o.id == optionId,
          orElse: () => group.options.first,
        );
        variantTexts.add(option.name);
      }
    }

    return variantTexts.join(', ');
  }
}

class OrderListSection extends StatelessWidget {
  final Map<String, CartItem> cart;
  final PromoValidation? appliedPromo;
  final Function(Product, {Map<String, String>? selectedVariants}) onAddToCart;
  final Function(String) onRemoveFromCart;
  final Function(CartItem) onShowNoteDialog;

  const OrderListSection({
    super.key,
    required this.cart,
    required this.appliedPromo,
    required this.onAddToCart,
    required this.onRemoveFromCart,
    required this.onShowNoteDialog,
  });

  List<Map<String, dynamic>> _getDisplayItems(BuildContext context) {
    final items = cart.entries
        .map((entry) => {'key': entry.key, 'item': entry.value})
        .toList();

    final bundleProduct = _getBundleProduct(context);
    if (bundleProduct != null) {
      items.add({
        'key': 'bundle_${appliedPromo!.bundleProductId}',
        'item': CartItem(
          product: bundleProduct,
          quantity: appliedPromo!.bundleRequiredQty,
          note: 'Bundle Item (Auto-added)',
        ),
      });
    }

    return items;
  }

  Product? _getBundleProduct(BuildContext context) {
    if (appliedPromo == null ||
        !appliedPromo!.isBundle ||
        !appliedPromo!.bundleAutoAdd) {
      return null;
    }

    final bundleProductId = appliedPromo!.bundleProductId!;

    if (cart.containsKey(bundleProductId)) {
      return null;
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    );

    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;

        return Container(
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: Colors.grey[300]!)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  AppLocalizations.get('order_list', locale),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final displayItems = _getDisplayItems(context);
                    return displayItems.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.shopping_cart_outlined,
                                  size: 64,
                                  color: Colors.grey[400],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  AppLocalizations.get('no_orders', locale),
                                  style: TextStyle(color: Colors.grey[600]),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: displayItems.length,
                            itemBuilder: (context, index) {
                              final entry = displayItems[index];
                              final cartKey = entry['key'] as String;
                              final cartItem = entry['item'] as CartItem;
                              final isVirtualBundle =
                                  !cart.containsKey(cartKey) &&
                                  appliedPromo != null &&
                                  appliedPromo!.isBundle &&
                                  appliedPromo!.bundleProductId ==
                                      cartItem.product.id;
                              return OrderItemCard(
                                cartKey: cartKey,
                                cartItem: cartItem,
                                currencyFormat: currencyFormat,
                                appliedPromo: appliedPromo,
                                isVirtualBundle: isVirtualBundle,
                                onAddToCart: onAddToCart,
                                onRemoveFromCart: onRemoveFromCart,
                                onShowNoteDialog: onShowNoteDialog,
                              );
                            },
                          );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
