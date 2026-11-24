# PIN Integration Guide - Shaokao Android App

## Overview

The PIN system is integrated into the Shaokao Android app for order and item cancellations. Only Captain and Superuser roles can access PIN features.

## Files Created

1. **pin_page.dart** - Main PIN management page
   - Set/update user PIN
   - View PIN usage instructions
   - Security tips

2. **pin_cancellation_dialog.dart** - Reusable dialog component
   - PIN verification dialog
   - Supports 3 cancellation types:
     - Full order cancellation
     - Single item cancellation
     - Quantity reduction

3. **menu_items.dart** (updated)
   - Added PIN menu item with Captain/Superuser role restriction

## How to Use PIN Features

### 1. Add Route to Navigation

In your routing configuration file, add:

```dart
// Example in main.dart or routing file
GetPage(
  name: '/pin',
  page: () => const PinPage(),
  binding: PinBinding(),
  middlewares: [
    AuthMiddleware(),
    RoleMiddleware(allowedRoles: ['Captain', 'Superuser']),
  ],
),
```

### 2. Set User PIN

Navigate to PIN page from menu → Enter 6-digit PIN → Click Save

The PIN will be saved to the backend and stored securely.

### 3. Cancel Full Order

Example implementation in order detail page:

```dart
// Add button in order detail
ElevatedButton.icon(
  onPressed: () {
    showPinCancellationDialog(
      context: context,
      orderId: orderId,
      type: CancellationType.fullOrder,
      onSuccess: () {
        // Refresh order detail
        _refreshOrderDetail();
        
        // Show notification
        NotificationService.showSuccess('Pesanan berhasil dibatalkan');
      },
    );
  },
  icon: const Icon(Icons.close),
  label: const Text('Batalkan Pesanan'),
  style: ElevatedButton.styleFrom(
    backgroundColor: Colors.red,
  ),
),
```

### 4. Cancel Single Item

Example implementation in item list:

```dart
// In item tile
PopupMenuButton(
  itemBuilder: (context) => [
    PopupMenuItem(
      child: Row(
        children: const [
          Icon(Icons.cancel, color: Colors.red),
          SizedBox(width: 8),
          Text('Batalkan Item'),
        ],
      ),
      value: 'cancel',
    ),
  ],
  onSelected: (value) {
    if (value == 'cancel') {
      showPinCancellationDialog(
        context: context,
        orderId: orderId,
        itemId: item.id,
        itemName: item.productName,
        type: CancellationType.singleItem,
        onSuccess: () {
          _refreshOrderDetail();
        },
      );
    }
  },
),
```

### 5. Reduce Item Quantity

Example implementation:

```dart
// In item options
PopupMenuItem(
  child: Row(
    children: const [
      Icon(Icons.remove, color: Colors.orange),
      SizedBox(width: 8),
      Text('Kurangi Jumlah'),
    ],
  ),
  value: 'reduce',
),

// Handle reduce action
if (value == 'reduce') {
  showPinCancellationDialog(
    context: context,
    orderId: orderId,
    itemId: item.id,
    itemName: item.productName,
    currentQty: item.quantity,
    type: CancellationType.reduceQty,
    onSuccess: () {
      _refreshOrderDetail();
    },
  );
}
```

## API Integration

The PIN dialog automatically handles:

✅ PIN verification
✅ PIN formatting validation (6 digits)
✅ Failed attempt tracking (3 attempts, 15-min lockout)
✅ Quantity validation (for reduce-qty action)
✅ Error handling and user feedback

### Endpoints Used

```
POST /stores/active/pin/orders/{orderId}/cancel-full
POST /stores/active/pin/orders/{orderId}/items/{itemId}/cancel
POST /stores/active/pin/orders/{orderId}/items/{itemId}/reduce-qty
PUT  /users/profile/pin
```

## Security Features

🔐 **PIN Encryption** - PINs are sent over HTTPS
🔐 **Attempt Limiting** - Max 3 failed attempts, 15-minute lockout
🔐 **Role-Based Access** - Only Captain and Superuser
🔐 **Audit Trail** - All cancellations logged with reason
🔐 **Stock Restoration** - Automatic stock update on cancellation

## Error Handling

The dialog automatically handles:

- Invalid PIN format (must be 6 digits)
- Invalid PIN (wrong code)
- Locked account (too many attempts)
- Network errors
- Item not found
- Insufficient quantity (for reduce-qty)

## UI/UX Features

✨ **Real-time feedback** - Shows remaining attempts
✨ **Clear warnings** - Orange header indicates dangerous operation
✨ **Optional reasons** - Users can add cancellation reason
✨ **PIN visibility toggle** - Eye icon to show/hide PIN
✨ **Loading states** - Visual feedback during processing

## Customization

### Change Dialog Colors

Edit in `pin_cancellation_dialog.dart`:

```dart
// Warning header color
Icon(
  Icons.warning_amber_rounded,
  color: Colors.orange, // Change this
  size: 28,
),

// Confirm button color
style: ElevatedButton.styleFrom(
  backgroundColor: Colors.red, // Change this
),
```

### Change Endpoints

If using different API paths, update in `pin_cancellation_dialog.dart`:

```dart
// Modify endpoint construction
switch (widget.type) {
  case CancellationType.fullOrder:
    endpoint = '/your-custom-path/orders/${widget.orderId}/cancel';
    break;
  // ... other cases
}
```

### Add More Cancellation Types

1. Add to `CancellationType` enum:
```dart
enum CancellationType { 
  fullOrder, 
  singleItem, 
  reduceQty,
  myNewType, // Add here
}
```

2. Add case handling:
```dart
case CancellationType.myNewType:
  // Your logic here
  break;
```

## Testing

### Test PIN Setup

1. Login as Captain or Superuser
2. Go to PIN menu
3. Enter 6-digit PIN
4. Click Save PIN
5. Verify success message

### Test Order Cancellation

1. Create an order
2. Go to order detail
3. Click "Batalkan Pesanan"
4. Enter correct PIN → Should succeed
5. Click "Batalkan Pesanan" again
6. Enter wrong PIN 3 times → Should be locked for 15 minutes

### Test Item Cancellation

1. Open order with multiple items
2. Click item options → "Batalkan Item"
3. Enter correct PIN
4. Verify item is marked as void
5. Verify stock is restored

### Test Quantity Reduction

1. Open item with qty > 1
2. Click item options → "Kurangi Jumlah"
3. Enter qty to remove
4. Enter correct PIN
5. Verify qty is reduced
6. Verify stock is partially restored

## Troubleshooting

### PIN Dialog Not Showing

- Check if user role is Captain or Superuser
- Verify `showPinCancellationDialog` is called correctly
- Check console for error messages

### API Errors

- Verify store_id is correctly passed in endpoints
- Check Bearer token in Authorization header
- Verify backend PIN routes are registered

### PIN Not Saving

- Ensure PIN is exactly 6 digits
- Check DioClient is correctly initialized
- Verify user has permission to update PIN

## Future Enhancements

🔄 **Biometric PIN** - Use fingerprint/face recognition for security
🔄 **PIN History** - Show all cancellations made by user
🔄 **Batch Cancellation** - Cancel multiple items at once with single PIN
🔄 **PIN Analytics** - Dashboard showing cancellation trends
🔄 **Email Notifications** - Alert manager when order is cancelled

## Support

For issues or questions:
1. Check error messages in PIN dialog
2. Review backend logs
3. Verify user role and permissions
4. Check network connectivity

---

**Version**: 1.0
**Last Updated**: November 2026
