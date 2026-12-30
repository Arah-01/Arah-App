import * as crypto from "crypto";
import {
  CreateOrderInput,
  CreateOrderOutput,
  PaymentGatewayAdapter,
  RefundOrderInput,
  ReleasePayoutInput,
} from "./types";

export class SandboxGatewayAdapter implements PaymentGatewayAdapter {
  readonly name = "sandbox";

  async createOrder(input: CreateOrderInput): Promise<CreateOrderOutput> {
    const gatewayOrderId = `sbx_ord_${crypto.randomBytes(6).toString("hex")}`;
    return {
      gatewayOrderId,
      gatewayName: this.name,
      clientPayload: {
        mode: "sandbox",
        orderId: input.orderId,
        gatewayOrderId,
        amountMinor: input.amountMinor,
        currency: input.currency,
      },
    };
  }

  async releasePayout(_input: ReleasePayoutInput): Promise<{ transferId: string }> {
    return {
      transferId: `sbx_trf_${crypto.randomBytes(6).toString("hex")}`,
    };
  }

  async refundOrder(_input: RefundOrderInput): Promise<{ refundId: string }> {
    return {
      refundId: `sbx_ref_${crypto.randomBytes(6).toString("hex")}`,
    };
  }
}
