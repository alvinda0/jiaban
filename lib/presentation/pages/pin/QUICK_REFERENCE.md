# PIN System - Quick Reference Card

## 🚀 Quick Start

### 1. Add PIN Page to Navigation

```dart
// In your routing file
GetPage(
  name: '/pin',
  page: () => const PinPage(),
),
```

### 2. Use PIN Cancellation Dialog

```dart
import 'package:shaokao/presentation/pages/pin/pin_cancellation_dialog.dart';

// Cancel full order
showPinCancellationDialog(
  context: context,
  orderId: 'order-123',
  type: CancellationType.fullOrder,
  onSuccess: () => _refreshOrder(),
);

// Cancel single item
showPinCancellationDialog(
  context: context,
  orderId: 'order-123',
  itemId: 'item-456',
  itemName: 'Nasi Goreng',
  type: CancellationType.singleItem,
  onSuccess: () => _refreshOrder(),
);

// Reduce quantity
showPinCancellationDialog(
  context: context,
  orderId: 'order-123',
  itemId: 'item-456',
  itemName: 'Nasi Goreng',
  currentQty: 5,
  type: CancellationType.reduceQty,
  onSuccess: () => _refreshOrder(),
);
```

## 📋 Cancellation Types

```dart
enum CancellationType {
  fullOrder,      // Void entire order
  singleItem,     // Cancel one item
  reduceQty,      // Reduce item quantity
}
```

## 🔐 PIN Requirements

- **Length**: Exactly 6 digits
- **Format**: Numbers only (0-9)
- **Role**: Captain or Superuser
- **Storage**: Encrypted in database
- **Attempts**: Max 3 failed, 15-min lockout

## 📱 UI Components

### PIN Page
```dart
const PinPage()  // Shows PIN setup and instructions
```

### Cancellation Dialog
```dart
PinCancellationDialog(
  orderId: 'order-123',
  itemId: 'item-456',           // Optional
  itemName: 'Product Name',      // Optional
  currentQty: 5,                 // For reduceQty only
  type: CancellationType.fullOrder,
  onSuccess: () {},              // Callback on success
)
```

## 🔌 Backend Endpoints

```
POST   /stores/{storeId}/pin
       Verify PIN

POST   /stores/{storeId}/pin/orders/{orderId}/cancel-full
       Cancel entire order

POST   /stores/{storeId}/pin/orders/{orderId}/items/{itemId}/cancel
       Cancel single item

POST   /stores/{storeId}/pin/orders/{orderId}/items/{itemId}/reduce-qty
       Reduce item quantity

PUT    /users/profile/pin
       Set/update user PIN

DELETE /users/{userId}/pin
       Remove PIN (superuser only)
```

## 📨 Request Body Examples

### Set PIN
```json
{
  "pin": "123456"
}
```

### Cancel Full Order
```json
{
  "pin": "123456",
  "reason": "Customer changed mind"
}
```

### Cancel Item
```json
{
  "pin": "123456",
  "reason": "Wrong item served"
}
```

### Reduce Quantity
```json
{
  "pin": "123456",
  "qtyToRemove": 2,
  "reason": "Customer only needs 1"
}
```

## ⚠️ Error Codes

| Code | Message | Cause |
|------|---------|-------|
| 400 | Order ID and PIN required | Missing fields |
| 401 | Invalid PIN | Wrong PIN |
| 403 | Unauthorized | Not Captain/Superuser |
| 404 | Order/Item not found | Invalid ID |
| 429 | Account locked | 3 failed attempts |

## 🎯 Implementation Checklist

### Backend Setup
- [ ] Run PIN migration
- [ ] Register PIN routes
- [ ] Test all endpoints
- [ ] Verify role checks
- [ ] Test error handling

### Frontend Setup
- [ ] Add route to navigation
- [ ] Add role middleware
- [ ] Import dialog component
- [ ] Add buttons to order detail
- [ ] Test all cancellation types

### Testing
- [ ] Test PIN setup
- [ ] Test valid PIN
- [ ] Test invalid PIN
- [ ] Test lockout
- [ ] Test stock restoration
- [ ] Test audit trail

## 💡 Pro Tips

**Show PIN Dialog in Order Detail**
```dart
// Add button to order detail page
ElevatedButton(
  onPressed: () => showPinCancellationDialog(
    context: context,
    orderId: orderId,
    type: CancellationType.fullOrder,
    onSuccess: () => _refreshOrderDetail(),
  ),
  child: const Text('Cancel Order'),
)
```

**Handle Success Callback**
```dart
void _refreshOrderDetail() {
  // Reload order from backend
  _loadOrderDetail();
  
  // Show confirmation
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Order cancelled')),
  );
}
```

**Add to Popup Menu**
```dart
PopupMenuButton<String>(
  itemBuilder: (context) => [
    const PopupMenuItem(
      value: 'cancel',
      child: Text('Cancel Order'),
    ),
  ],
  onSelected: (value) {
    if (value == 'cancel') {
      showPinCancellationDialog(...);
    }
  },
)
```

## 🔍 Debugging

### Check PIN Dialog Appears
```dart
// Add logging
print('PIN Dialog showing for order: $orderId');
print('Type: ${widget.type}');
```

### Monitor API Calls
```dart
// Enable Dio logging
dioClient.dio.interceptors.add(
  LoggingInterceptor(), // Add your logging interceptor
);
```

### Verify Role Access
```dart
// In any page
final userRole = /* get from auth provider */;
print('User role: $userRole');
print('Can use PIN: ${['Captain', 'Superuser'].contains(userRole)}');
```

## 📚 File Locations

- **UI Page**: `lib/presentation/pages/pin/pin_page.dart`
- **Dialog**: `lib/presentation/pages/pin/pin_cancellation_dialog.dart`
- **Menu**: `lib/core/constants/menu_items.dart`
- **API Guide**: `backend/docs/PIN_API.md`
- **Integration Guide**: `lib/presentation/pages/pin/PIN_INTEGRATION_GUIDE.md`

## 🔗 Related Resources

- PIN API Documentation: `/backend/docs/PIN_API.md`
- Integration Guide: `PIN_INTEGRATION_GUIDE.md`
- Implementation Summary: See artifact

---

**Quick Start Time**: ~15 minutes  
**Integration Difficulty**: ⭐⭐ (Easy-Medium)  
**Testing Time**: ~30 minutes

