export interface CreateOrderInput {
  orderId: string;
  taskId: string;
  amountMinor: number;       // e.g., 10000 = ₹100.00 or $100.00
  currency: string;          // 'INR', 'USD', etc.
  buyerId: string;
  sellerId: string;
}

export interface CreateOrderOutput {
  gatewayOrderId: string;
  gatewayName: string;       // 'sandbox' | 'razorpay' | 'stripe'
  clientPayload?: Record<string, unknown>;
}

export interface ReleasePayoutInput {
  orderId: string;
  gatewayOrderId: string;
  sellerId: string;
  sellerPayoutMinor: number; // 91% in minor units
  platformFeeMinor: number;  // 9% in minor units
  currency: string;
}

export interface RefundOrderInput {
  orderId: string;
  gatewayOrderId: string;
  amountMinor: number;
  currency: string;
  reason: string;
}

export interface PaymentGatewayAdapter {
  readonly name: string;
  createOrder(input: CreateOrderInput): Promise<CreateOrderOutput>;
  releasePayout(input: ReleasePayoutInput): Promise<{ transferId: string }>;
  refundOrder(input: RefundOrderInput): Promise<{ refundId: string }>;
}
