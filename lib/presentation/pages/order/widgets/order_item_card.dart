import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../data/models/product/product_response.dart';
import '../../../../data/models/promotion/promo_validation_response.dart';
import 'order_list_section.dart';

class OrderItemCard extends StatelessWidget {
  final String cartKey; // Add cartKey parameter
  final CartItem cartItem;
  final NumberFormat currencyFormat;
  final PromoValidation? appliedPromo;
  final bool isVirtualBundle;
  final Function(Product, {Map<String, String>? selectedVariants}) onAddToCart;
  final Function(String) onRemoveFromCart; // This now receives cartKey
  final Function(CartItem) onShowNoteDialog;

  const OrderItemCard({
    super.key,
    required this.cartKey,
    required this.cartItem,
    required this.currencyFormat,
    required this.appliedPromo,
    required this.isVirtualBundle,
    required this.onAddToCart,
    required this.onRemoveFromCart,
    required this.onShowNoteDialog,
  });

  @override
  Widget build(BuildContext context) {
    final isPartOfBundle = appliedPromo != null && 
                          appliedPromo!.isBundle && 
                          appliedPromo!.bundleProductId == cartItem.product.id;
    
    String priceDisplay = currencyFormat.format(cartItem.product.basePrice);
    String? bundleBreakdown;
    
    if (isVirtualBundle) {
      priceDisplay = '${currencyFormat.format(appliedPromo!.bundlePrice)} (Bundle Price)';
      final bundleQty = appliedPromo!.bundleRequiredQty;
      if (bundleQty > 1) {
        final paidItems = 1;
        final freeItems = bundleQty - 1;
        bundleBreakdown = '${paidItems}reg+${freeItems}free';
      }
    } else if (isPartOfBundle) {
      if (cartItem.quantity >= appliedPromo!.bundleRequiredQty) {
        final bundleCount = (cartItem.quantity / appliedPromo!.bundleRequiredQty).floor();
        final remainingQty = cartItem.quantity % appliedPromo!.bundleRequiredQty;
        
        if (bundleCount > 0) {
          final bundleTotal = bundleCount * appliedPromo!.bundlePrice;
          final regularTotal = remainingQty * cartItem.product.basePrice;
          final totalPrice = bundleTotal + regularTotal;
          
          priceDisplay = '${currencyFormat.format(totalPrice)} (Bundle)';
          
          final bundleRequiredQty = appliedPromo!.bundleRequiredQty;
          final paidItemsPerBundle = 1;
          final freeItemsPerBundle = bundleRequiredQty - 1;
          final totalPaidItems = bundleCount * paidItemsPerBundle;
          final totalFreeItems = bundleCount * freeItemsPerBundle;
          
          if (remainingQty > 0) {
            bundleBreakdown = '${totalPaidItems}reg+${totalFreeItems}free+${remainingQty}reg';
          } else {
            bundleBreakdown = '${totalPaidItems}reg+${totalFreeItems}free';
          }
        }
      } else {
        priceDisplay = '${currencyFormat.format(cartItem.product.basePrice * cartItem.quantity)} (Regular)';
        final needed = appliedPromo!.bundleRequiredQty - cartItem.quantity;
        bundleBreakdown = '+$needed untuk bundle';
      }
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: (isPartOfBundle || isVirtualBundle) ? Border.all(color: Colors.blue, width: 2) : null,
          color: isVirtualBundle ? Colors.blue.withValues(alpha: 0.05) : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isPartOfBundle || isVirtualBundle) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isVirtualBundle ? Colors.green : Colors.blue,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isVirtualBundle ? Icons.auto_awesome : Icons.card_giftcard, 
                        color: Colors.white, 
                        size: 14
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isVirtualBundle 
                          ? 'AUTO-ADDED: ${appliedPromo!.name}' 
                          : 'BUNDLE: ${appliedPromo!.name}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: cartItem.product.imageUrl.isNotEmpty
                        ? Image.network(
                            cartItem.product.imageUrl,
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                width: 60,
                                height: 60,
                                color: Colors.grey[200],
                                child: const Center(
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                width: 60,
                                height: 60,
                                color: Colors.grey[200],
                                child: const Icon(Icons.broken_image, color: Colors.grey),
                              );
                            },
                          )
                        : Container(
                            width: 60,
                            height: 60,
                            color: Colors.grey[200],
                            child: const Icon(Icons.image, color: Colors.grey),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cartItem.product.name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        // Display variant info if available
                        if (cartItem.getVariantText().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            cartItem.getVariantText(),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          priceDisplay,
                          style: TextStyle(
                              color: isPartOfBundle ? Colors.blue : Colors.blue,
                              fontSize: 14,
                              fontWeight: FontWeight.w500),
                        ),
                        if (bundleBreakdown != null) ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: bundleBreakdown.startsWith('+') 
                                ? Colors.orange.withValues(alpha: 0.1)
                                : Colors.green.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: bundleBreakdown.startsWith('+')
                                  ? Colors.orange.withValues(alpha: 0.3)
                                  : Colors.green.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  bundleBreakdown.startsWith('+') 
                                    ? Icons.info_outline 
                                    : Icons.local_offer,
                                  size: 12,
                                  color: bundleBreakdown.startsWith('+') 
                                    ? Colors.orange 
                                    : Colors.green,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    bundleBreakdown,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: bundleBreakdown.startsWith('+') 
                                        ? Colors.orange 
                                        : Colors.green,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: isVirtualBundle 
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.auto_awesome, size: 16, color: Colors.green),
                              const SizedBox(width: 8),
                              Text(
                                '${cartItem.quantity}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ],
                          ),
                        )
                      : Row(
                          children: [
                            IconButton(
                              onPressed: () => onRemoveFromCart(cartKey),
                              icon: const Icon(Icons.remove, size: 18),
                              padding: const EdgeInsets.all(8),
                              constraints: const BoxConstraints(),
                              style: IconButton.styleFrom(backgroundColor: Colors.grey[100]),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(
                                '${cartItem.quantity}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ),
                            IconButton(
                              onPressed: () => onAddToCart(cartItem.product, selectedVariants: cartItem.selectedVariants),
                              icon: const Icon(Icons.add, size: 18),
                              padding: const EdgeInsets.all(8),
                              constraints: const BoxConstraints(),
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.blue,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (cartItem.note.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    children: [
                      const Text('Catatan: ', style: TextStyle(fontWeight: FontWeight.bold)),
                      Expanded(child: Text(cartItem.note, style: const TextStyle(fontSize: 14))),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              if (!isVirtualBundle)
                TextButton.icon(
                  onPressed: () => onShowNoteDialog(cartItem),
                  icon: const Icon(Icons.edit, size: 16),
                  label: Text(
                    cartItem.note.isEmpty ? 'Tambahkan Catatan' : 'Edit Catatan',
                    style: const TextStyle(fontSize: 14),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.blue,
                    padding: EdgeInsets.zero,
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Item ini akan otomatis ditambahkan dengan promo bundle',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
