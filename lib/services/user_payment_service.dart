import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

enum EscrowOrderStatus {
  paymentPending,
  heldInEscrow,
  delivered,
  disputed,
  completedReleased,
  refunded;

  static EscrowOrderStatus fromCode(String? code) {
    switch (code) {
      case 'PAYMENT_PENDING':
        return EscrowOrderStatus.paymentPending;
      case 'HELD_IN_ESCROW':
        return EscrowOrderStatus.heldInEscrow;
      case 'DELIVERED':
        return EscrowOrderStatus.delivered;
      case 'DISPUTED':
        return EscrowOrderStatus.disputed;
      case 'COMPLETED_RELEASED':
        return EscrowOrderStatus.completedReleased;
      case 'REFUNDED':
        return EscrowOrderStatus.refunded;
      default:
        return EscrowOrderStatus.paymentPending;
    }
  }
}

enum RefundScenario {
  buyerCancelBeforeAccept('BUYER_CANCEL_BEFORE_ACCEPT'),
  buyerVoluntaryCancelAfterAccept('BUYER_VOLUNTARY_CANCEL_AFTER_ACCEPT'),
  sellerFailedOrMissedDeadline('SELLER_FAILED_OR_MISSED_DEADLINE');

  const RefundScenario(this.code);
  final String code;
}

class EscrowOrderModel {
  EscrowOrderModel({
    required this.orderId,
    required this.taskId,
    required this.buyerId,
    required this.sellerId,
    required this.currency,
    required this.amountMinor,
    required this.platformFeeMinor,
    required this.sellerPayoutMinor,
    required this.status,
    this.gatewayOrderId,
    this.gatewayPaymentId,
    this.gatewayTransferId,
    this.disputeReason,
    this.refundScenario,
    this.refundAmountMinor,
    this.retainedFeeMinor,
    this.gatewayFeeAbsorbedBy,
  });

  final String orderId;
  final String taskId;
  final String buyerId;
  final String sellerId;
  final String currency;
  final int amountMinor;
  final int platformFeeMinor;
  final int sellerPayoutMinor;
  final EscrowOrderStatus status;
  final String? gatewayOrderId;
  final String? gatewayPaymentId;
  final String? gatewayTransferId;
  final String? disputeReason;
  final String? refundScenario;
  final int? refundAmountMinor;
  final int? retainedFeeMinor;
  final String? gatewayFeeAbsorbedBy;

  factory EscrowOrderModel.fromMap(String id, Map<String, dynamic> map) {
    return EscrowOrderModel(
      orderId: id,
      taskId: (map['taskId'] ?? '') as String,
      buyerId: (map['buyerId'] ?? '') as String,
      sellerId: (map['sellerId'] ?? '') as String,
      currency: (map['currency'] ?? 'USD') as String,
      amountMinor: (map['amountMinor'] ?? 0) as int,
      platformFeeMinor: (map['platformFeeMinor'] ?? 0) as int,
      sellerPayoutMinor: (map['sellerPayoutMinor'] ?? 0) as int,
      status: EscrowOrderStatus.fromCode(map['status'] as String?),
      gatewayOrderId: map['gatewayOrderId'] as String?,
      gatewayPaymentId: map['gatewayPaymentId'] as String?,
      gatewayTransferId: map['gatewayTransferId'] as String?,
      disputeReason: map['disputeReason'] as String?,
      refundScenario: map['refundScenario'] as String?,
      refundAmountMinor: (map['refundAmountMinor'] as num?)?.toInt(),
      retainedFeeMinor: (map['retainedFeeMinor'] as num?)?.toInt(),
      gatewayFeeAbsorbedBy: map['gatewayFeeAbsorbedBy'] as String?,
    );
  }
}

class CreateEscrowOrderResult {
  CreateEscrowOrderResult({
    required this.orderId,
    required this.gatewayOrderId,
    required this.amountMinor,
    required this.platformFeeMinor,
    required this.sellerPayoutMinor,
    required this.currency,
  });

  final String orderId;
  final String gatewayOrderId;
  final int amountMinor;
  final int platformFeeMinor;
  final int sellerPayoutMinor;
  final String currency;

  factory CreateEscrowOrderResult.fromJson(Map<String, dynamic> json) {
    return CreateEscrowOrderResult(
      orderId: json['orderId'] as String,
      gatewayOrderId: json['gatewayOrderId'] as String,
      amountMinor: (json['amountMinor'] as num).toInt(),
      platformFeeMinor: (json['platformFeeMinor'] as num).toInt(),
      sellerPayoutMinor: (json['sellerPayoutMinor'] as num).toInt(),
      currency: json['currency'] as String,
    );
  }
}

class RefundOrderResult {
  RefundOrderResult({
    required this.status,
    required this.refundId,
    required this.refundScenario,
    required this.refundAmountMinor,
    required this.retainedFeeMinor,
    required this.currency,
  });

  final String status;
  final String refundId;
  final String refundScenario;
  final int refundAmountMinor;
  final int retainedFeeMinor;
  final String currency;

  factory RefundOrderResult.fromJson(Map<String, dynamic> json) {
    return RefundOrderResult(
      status: json['status'] as String,
      refundId: json['refundId'] as String,
      refundScenario: json['refundScenario'] as String,
      refundAmountMinor: (json['refundAmountMinor'] as num).toInt(),
      retainedFeeMinor: (json['retainedFeeMinor'] as num).toInt(),
      currency: json['currency'] as String,
    );
  }
}

class PaymentApiException implements Exception {
  PaymentApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() =>
      statusCode != null ? 'PaymentApiException ($statusCode): $message' : message;
}

class UserPaymentService {
  UserPaymentService({
    required this.backendBaseUrl,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    Dio? dio,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: backendBaseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 20),
                headers: {'Content-Type': 'application/json'},
              ),
            );

  final String backendBaseUrl;
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final Dio _dio;

  Future<Options> _authOptions() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw PaymentApiException('User is not signed in.');
    }
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw PaymentApiException('Failed to fetch Firebase ID token.');
    }
    return Options(
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );
  }

  Future> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: body,
        options: await _authOptions(),
      );
      final data = response.data;
      if (data is Map<String, dynamic>) {
        return data;
      }
      return <String, dynamic>{};
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      final respData = e.response?.data;
      String message = e.message ?? 'Network request failed.';
      if (respData is Map<String, dynamic>) {
        message = (respData['error'] ?? respData['message'] ?? message).toString();
      } else if (respData != null) {
        message = respData.toString();
      }
      throw PaymentApiException(message, statusCode: statusCode);
    }
  }

  Future<CreateEscrowOrderResult> createEscrowOrder({
    required String taskId,
    required String currency,
    String? billingName,
    String? countryCode,
  }) async {
    final payload = <String, dynamic>{
      'taskId': taskId,
      'currency': currency.toUpperCase(),
      if (billingName != null && billingName.isNotEmpty)
        'billingName': billingName,
      if (countryCode != null && countryCode.isNotEmpty)
        'countryCode': countryCode.toUpperCase(),
    };
    final json = await _post('/createEscrowOrder', payload);
    return CreateEscrowOrderResult.fromJson(json);
  }

  Future<void> releasePayout(String orderId) async {
    await _post('/releasePayout', {'orderId': orderId});
  }

  Future<RefundOrderResult> refundOrder({
    required String orderId,
    required String reason,
    required RefundScenario refundScenario,
    bool sellerAccepted = false,
  }) async {
    final json = await _post('/refundOrder', {
      'orderId': orderId,
      'reason': reason,
      'refundScenario': refundScenario.code,
      'sellerAccepted': sellerAccepted,
    });
    return RefundOrderResult.fromJson(json);
  }

  Future<void> raiseDispute({
    required String orderId,
    required String reason,
  }) async {
    await _post('/raiseDispute', {
      'orderId': orderId,
      'reason': reason,
    });
  }

  Stream<EscrowOrderModel?> watchOrder(String orderId) {
    return _firestore
        .collection('escrow_orders')
        .doc(orderId)
        .snapshots()
        .map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return EscrowOrderModel.fromMap(doc.id, data);
    });
  }

  void dispose() {
    _dio.close();
  }
}
