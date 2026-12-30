/// Temporary safety switch for delivery.
///
/// While false, no order can be moved to Delivered from this app, because
/// there is no secure way to attach the actual work yet.
///
/// To reconnect: send the work through the future backend submission method
/// (from `SubmitWorkScreen`), let a successful submission mark the order
/// delivered, then turn this on or remove it.
const bool kDeliveryAvailable = false;

const String kDeliveryUnavailableMessage = 'Delivery is temporarily '
    'unavailable until secure work submission is ready.';
