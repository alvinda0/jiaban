import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

enum OrderQueueStatus { pending, syncing, success, failed }

class QueuedOrder {
  final String id;
  final Map<String, dynamic> orderData;
  final DateTime createdAt;
  OrderQueueStatus status;
  String? errorMessage;
  int retryCount;

  QueuedOrder({
    required this.id,
    required this.orderData,
    required this.createdAt,
    this.status = OrderQueueStatus.pending,
    this.errorMessage,
    this.retryCount = 0,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'order_data': orderData,
    'created_at': createdAt.toIso8601String(),
    'status': status.toString(),
    'error_message': errorMessage,
    'retry_count': retryCount,
  };

  factory QueuedOrder.fromJson(Map<String, dynamic> json) => QueuedOrder(
    id: json['id'] as String,
    orderData: json['order_data'] as Map<String, dynamic>,
    createdAt: DateTime.parse(json['created_at'] as String),
    status: OrderQueueStatus.values.firstWhere(
      (e) => e.toString() == json['status'],
      orElse: () => OrderQueueStatus.pending,
    ),
    errorMessage: json['error_message'] as String?,
    retryCount: json['retry_count'] as int? ?? 0,
  );
}

class OrderQueueService extends ChangeNotifier {
  late Box _queueBox;
  static const String _queueKey = 'order_queue';
  
  List<QueuedOrder> _queue = [];
  List<QueuedOrder> get queue => List.unmodifiable(_queue);
  
  int get pendingCount => _queue.where((o) => o.status == OrderQueueStatus.pending).length;
  int get totalCount => _queue.length;
  
  Future<void> initialize() async {
    _queueBox = await Hive.openBox('order_queue');
    await _loadQueue();
    debugPrint('✅ Order queue service initialized (${_queue.length} items in queue)');
  }
  
  /// Load queue dari storage
  Future<void> _loadQueue() async {
    try {
      final queueJson = _queueBox.get(_queueKey) as String?;
      if (queueJson != null) {
        final decoded = jsonDecode(queueJson) as List;
        _queue = decoded
            .map((item) => QueuedOrder.fromJson(item as Map<String, dynamic>))
            .toList();
        debugPrint('📦 Loaded ${_queue.length} queued orders');
      }
    } catch (e) {
      debugPrint('❌ Error loading queue: $e');
      _queue = [];
    }
  }
  
  /// Save queue ke storage
  Future<void> _saveQueue() async {
    try {
      final queueJson = jsonEncode(_queue.map((o) => o.toJson()).toList());
      await _queueBox.put(_queueKey, queueJson);
      debugPrint('✅ Queue saved (${_queue.length} items)');
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error saving queue: $e');
    }
  }
  
  /// Tambah order ke queue (saat offline)
  Future<void> queueOrder(Map<String, dynamic> orderData) async {
    try {
      final queuedOrder = QueuedOrder(
        id: '${DateTime.now().millisecondsSinceEpoch}_${_queue.length}',
        orderData: orderData,
        createdAt: DateTime.now(),
      );
      
      _queue.add(queuedOrder);
      await _saveQueue();
      
      debugPrint('📦 Order queued: ${queuedOrder.id}');
    } catch (e) {
      debugPrint('❌ Error queueing order: $e');
      rethrow;
    }
  }
  
  /// Update status order di queue
  Future<void> updateStatus(
    String orderId,
    OrderQueueStatus status, {
    String? errorMessage,
  }) async {
    try {
      final index = _queue.indexWhere((o) => o.id == orderId);
      if (index != -1) {
        _queue[index].status = status;
        _queue[index].errorMessage = errorMessage;
        if (status == OrderQueueStatus.pending || status == OrderQueueStatus.syncing) {
          _queue[index].retryCount++;
        }
        
        await _saveQueue();
        debugPrint('🔄 Order $orderId status updated to: $status');
      }
    } catch (e) {
      debugPrint('❌ Error updating order status: $e');
    }
  }
  
  /// Remove order dari queue
  Future<void> removeOrder(String orderId) async {
    try {
      _queue.removeWhere((o) => o.id == orderId);
      await _saveQueue();
      debugPrint('✅ Order $orderId removed from queue');
    } catch (e) {
      debugPrint('❌ Error removing order: $e');
    }
  }
  
  /// Get pending orders
  List<QueuedOrder> getPendingOrders() {
    return _queue.where((o) => o.status == OrderQueueStatus.pending).toList();
  }
  
  /// Get failed orders
  List<QueuedOrder> getFailedOrders() {
    return _queue.where((o) => o.status == OrderQueueStatus.failed).toList();
  }
  
  /// Clear queue
  Future<void> clearQueue() async {
    try {
      _queue.clear();
      await _saveQueue();
      debugPrint('🗑️ Queue cleared');
    } catch (e) {
      debugPrint('❌ Error clearing queue: $e');
    }
  }
  
  /// Get queue statistics
  Map<String, dynamic> getStats() {
    final pending = _queue.where((o) => o.status == OrderQueueStatus.pending).length;
    final syncing = _queue.where((o) => o.status == OrderQueueStatus.syncing).length;
    final success = _queue.where((o) => o.status == OrderQueueStatus.success).length;
    final failed = _queue.where((o) => o.status == OrderQueueStatus.failed).length;
    
    return {
      'total': _queue.length,
      'pending': pending,
      'syncing': syncing,
      'success': success,
      'failed': failed,
      'oldest_pending': _queue
          .where((o) => o.status == OrderQueueStatus.pending)
          .fold<DateTime?>(null, (oldest, order) {
        if (oldest == null || order.createdAt.isBefore(oldest)) {
          return order.createdAt;
        }
        return oldest;
      }),
    };
  }
}
