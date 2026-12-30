/// Temporary safety switches for payment and refunds.
///
/// Both actions were client-side simulations that wrote order statuses
/// directly. While off, the app refuses them before any read, write or
/// notification. Server-side rules are still needed to stop other clients.
///
/// To reconnect: replace the direct writes in `FirestoreService.payOrder` /
/// `refundOrder` with the backend calls, then turn the switch on.
const bool kPaymentAvailable = false;
const bool kRefundAvailable = false;

const String kPaymentUnavailableMessage = 'Payment is temporarily unavailable '
    'while backend integration is pending.';
const String kRefundUnavailableMessage = 'Refund requests are temporarily '
    'unavailable in the app until backend integration is ready.';

/// Payout release is off too: there is no payment or payout integration, so
/// approving a delivery must not write `Completed` or say money was released.
const bool kPayoutAvailable = false;

const String kPayoutUnavailableMessage = 'Approval and payout are temporarily '
    'unavailable until backend integration is ready.';
