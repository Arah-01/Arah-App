/// Pure order / task lifecycle rules (no Flutter or Firebase imports, so they
/// can be unit tested). Status strings match `OrderStatus` and the task model.
class OrderActionException implements Exception {
  final String message;
  const OrderActionException(this.message);

  @override
  String toString() => message;
}

class OrderRules {
  OrderRules._();

  static const _accepted = ['AwaitingPayment', 'InEscrow', 'Delivered'];
  static const _pending = 'PendingApproval';

  /// An order the buyer has already accepted (or that is further along).
  static bool isAccepted(String status) => _accepted.contains(status);

  /// Fields to write on the task after one application for it is rejected,
  /// or null when the task must be left alone.
  ///
  /// [otherOrders] are the task's orders excluding the rejected one.
  static Map<String, dynamic>? taskUpdateAfterRejection({
    required String taskStatus,
    required String taskSellerId,
    required String rejectedSellerId,
    required List<({String sellerId, String status})> otherOrders,
  }) {
    // Never reopen a completed task, or take a task away from someone else.
    if (taskStatus != 'in_progress' || taskSellerId != rejectedSellerId) {
      return null;
    }

    final live = [
      ...otherOrders.where((o) => _accepted.contains(o.status)),
      ...otherOrders.where((o) => o.status == _pending),
    ];
    if (live.isEmpty) return {'status': 'open', 'sellerId': ''};

    // Another application or order is still live: hand the task to it.
    return {'sellerId': live.first.sellerId};
  }

  /// Whether a notification is addressed to the user as the SELLER of an
  /// order (see the createNotification calls in FirestoreService).
  static bool isSellerSideNotification(String type, String title) {
    switch (type) {
      case 'accepted':
      case 'rejected':
      case 'task_update':
      case 'payment':
      case 'released':
        return true;
      case 'refunded':
        return title == 'Order Refunded';
      default:
        return false;
    }
  }
}
