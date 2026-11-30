import 'package:flutter/material.dart';

import 'optimized_product_image.dart';

class OptimizedProductCard extends StatefulWidget {
  final String productId;
  final String productName;
  final String imageUrl;
  final num price;
  final bool isAvailable;
  final num stockQty;
  final int quantity;
  final VoidCallback? onAdd;
  final VoidCallback? onRemove;

  const OptimizedProductCard({
    Key? key,
    required this.productId,
    required this.productName,
    required this.imageUrl,
    required this.price,
    required this.isAvailable,
    required this.stockQty,
    required this.quantity,
    this.onAdd,
    this.onRemove,
  }) : super(key: key);

  @override
  State<OptimizedProductCard> createState() => _OptimizedProductCardState();
}

class _OptimizedProductCardState extends State<OptimizedProductCard> {
  // Check if product is sold out
  bool get isSoldOut => !widget.isAvailable || widget.stockQty <= 0;
  bool get canAddToCart => widget.isAvailable && widget.stockQty > 0;

  @override
  Widget build(BuildContext context) {
    // Use RepaintBoundary to isolate rendering
    return RepaintBoundary(
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Stack(
          children: [
            // Product content
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Image section - dengan lazy loading dan zoom on tap
                Expanded(
                  flex: 3,
                  child: InkWell(
                    onTap: widget.imageUrl.isNotEmpty
                        ? () => _showImagePreview(context, widget.imageUrl)
                        : null,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Background placeholder
                          Container(color: Colors.grey[200]),

                          // Actual image
                          OptimizedProductImage(
                            imageUrl: widget.imageUrl,
                            fit: BoxFit.cover,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Product info
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(6.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Product name
                        Text(
                          widget.productName,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: isSoldOut ? Colors.grey : Colors.black,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),

                        // Price
                        Text(
                          'Rp ${widget.price.toInt()}',
                          style: TextStyle(
                            color: isSoldOut ? Colors.grey : Colors.blue,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // SOLD OUT overlay
            if (isSoldOut)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'SOLD OUT',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Quantity badge (top right)
            if (canAddToCart && widget.quantity > 0)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${widget.quantity}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                ),
              ),

            // Add/Remove button (bottom right)
            if (canAddToCart)
              Positioned(
                bottom: 4,
                right: 4,
                child: widget.quantity > 0
                    ? // Show quantity controls when quantity > 0
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 3,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap: widget.onRemove,
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.remove,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Text(
                                '${widget.quantity}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: widget.onAdd,
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.add,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : // Show add button when quantity = 0
                      GestureDetector(
                        onTap: widget.onAdd,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.blue,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 3,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.add,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
              ),
          ],
        ),
      ),
    );
  }

  static void _showImagePreview(BuildContext context, String imageUrl) {
    final RenderBox renderBox = context.findRenderObject() as RenderBox;
    final position = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;

    // Calculate position: center horizontally, above the item vertically
    final screenSize = MediaQuery.of(context).size;
    final dialogWidth = 300.0;
    final dialogHeight = 350.0;

    final leftPos = (position.dx + size.width / 2) - (dialogWidth / 2);
    final topPos = (position.dy - dialogHeight - 10).clamp(
      0.0,
      screenSize.height - dialogHeight,
    );

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.3),
      builder: (BuildContext context) {
        return Stack(
          fit: StackFit.expand,
          children: [
            // Barrier to close on tap
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: const SizedBox.expand(),
            ),
            // Positioned preview dialog
            Positioned(
              top: topPos,
              left: leftPos.clamp(0.0, screenSize.width - dialogWidth),
              child: Container(
                width: dialogWidth,
                height: dialogHeight,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.5),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Image dengan zoom capability - no padding
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: InteractiveViewer(
                        panEnabled: true,
                        boundaryMargin: const EdgeInsets.all(50),
                        minScale: 0.5,
                        maxScale: 3.0,
                        child: Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Center(
                              child: CircularProgressIndicator(
                                value:
                                    loadingProgress.expectedTotalBytes != null
                                    ? loadingProgress.cumulativeBytesLoaded /
                                          loadingProgress.expectedTotalBytes!
                                    : null,
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) {
                            return const Center(
                              child: Icon(
                                Icons.broken_image,
                                size: 40,
                                color: Colors.grey,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    // Close button
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.7),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
