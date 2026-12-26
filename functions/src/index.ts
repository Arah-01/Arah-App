import * as admin from "firebase-admin";
import { onRequest } from "firebase-functions/v2/https";
import { SandboxGatewayAdapter } from "./gateways/sandboxAdapter";
import { PaymentGatewayAdapter } from "./gateways/types";

admin.initializeApp();
const db = admin.firestore();

// Modular factory: production mein currency/country ke hisaab se Razorpay/Stripe switch hoga
function getGatewayAdapter(_currency: string): PaymentGatewayAdapter {
  return new SandboxGatewayAdapter();
}

async function verifyAuth(req: any): Promise<admin.auth.DecodedIdToken> {
  const authHeader = req.headers.authorization || "";
  if (!authHeader.startsWith("Bearer ")) {
    throw { status: 401, message: "Missing or invalid Authorization header." };
  }
  const idToken = authHeader.slice(7);
  return admin.auth().verifyIdToken(idToken);
}

// 1. Create Escrow Order (9% fee, 91% seller payout)
export const createEscrowOrder = onRequest({ cors: true }, async (req, res) => {
  try {
    if (req.method !== "POST") {
      res.status(405).json({ error: "Method not allowed" });
      return;
    }
    const user = await verifyAuth(req);
    const { taskId, currency = "USD" } = req.body ?? {};
    if (!taskId) {
      res.status(400).json({ error: "taskId is required" });
      return;
    }

    const taskSnap = await db.collection("tasks").doc(taskId).get();
    if (!taskSnap.exists) {
      res.status(404).json({ error: "Task not found" });
      return;
    }
    const task = taskSnap.data()!;
    const amountMinor = Number(task.priceMinor);
    const sellerId = String(task.sellerId);

    if (!Number.isInteger(amountMinor) || amountMinor <= 0) {
      res.status(400).json({ error: "Invalid task priceMinor" });
      return;
    }

    const platformFeeMinor = Math.round(amountMinor * 0.09);
    const sellerPayoutMinor = amountMinor - platformFeeMinor;

    const orderRef = db.collection("escrow_orders").doc();
    const gateway = getGatewayAdapter(String(currency).toUpperCase());
    const gwOrder = await gateway.createOrder({
      orderId: orderRef.id,
      taskId,
      amountMinor,
      currency: String(currency).toUpperCase(),
      buyerId: user.uid,
      sellerId,
    });

    await orderRef.set({
      taskId,
      buyerId: user.uid,
      sellerId,
      currency: String(currency).toUpperCase(),
      amountMinor,
      platformFeeMinor,
      sellerPayoutMinor,
      status: "PAYMENT_PENDING",
      gatewayName: gwOrder.gatewayName,
      gatewayOrderId: gwOrder.gatewayOrderId,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    res.status(200).json({
      orderId: orderRef.id,
      gatewayOrderId: gwOrder.gatewayOrderId,
      amountMinor,
      platformFeeMinor,
      sellerPayoutMinor,
      currency: String(currency).toUpperCase(),
    });
  } catch (err: any) {
    res.status(err?.status ?? 500).json({ error: err?.message ?? "Internal error" });
  }
});

// 2. Release Payout (Buyer approval ya 48h review khatam hone par)
export const releasePayout = onRequest({ cors: true }, async (req, res) => {
  try {
    if (req.method !== "POST") {
      res.status(405).json({ error: "Method not allowed" });
      return;
    }
    const user = await verifyAuth(req);
    const { orderId } = req.body ?? {};
    if (!orderId) {
      res.status(400).json({ error: "orderId is required" });
      return;
    }

    const orderRef = db.collection("escrow_orders").doc(orderId);
    const snap = await orderRef.get();
    if (!snap.exists) {
      res.status(404).json({ error: "Order not found" });
      return;
    }

    const order = snap.data()!;
    if (order.buyerId !== user.uid) {
      res.status(403).json({ error: "Only the buyer can release payout" });
      return;
    }
    if (order.status !== "HELD_IN_ESCROW" && order.status !== "DELIVERED") {
      res.status(409).json({ error: `Cannot release in status ${order.status}` });
      return;
    }

    const gateway = getGatewayAdapter(order.currency);
    const result = await gateway.releasePayout({
      orderId,
      gatewayOrderId: order.gatewayOrderId,
      sellerId: order.sellerId,
      sellerPayoutMinor: order.sellerPayoutMinor,
      platformFeeMinor: order.platformFeeMinor,
      currency: order.currency,
    });

    await orderRef.update({
      status: "COMPLETED_RELEASED",
      gatewayTransferId: result.transferId,
      releasedAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    res.status(200).json({ status: "COMPLETED_RELEASED", transferId: result.transferId });
  } catch (err: any) {
    res.status(err?.status ?? 500).json({ error: err?.message ?? "Internal error" });
  }
});

// 3. Refund Order (Policy-aware: 3 distinct scenarios)
export const refundOrder = onRequest({ cors: true }, async (req, res) => {
  try {
    if (req.method !== "POST") {
      res.status(405).json({ error: "Method not allowed" });
      return;
    }
    const user = await verifyAuth(req);
    const {
      orderId,
      reason = "Order cancelled",
      refundScenario, // 'BUYER_CANCEL_BEFORE_ACCEPT' | 'BUYER_VOLUNTARY_CANCEL_AFTER_ACCEPT' | 'SELLER_FAILED_OR_MISSED_DEADLINE'
      sellerAccepted = false,
    } = req.body ?? {};

    if (!orderId) {
      res.status(400).json({ error: "orderId is required" });
      return;
    }

    const orderRef = db.collection("escrow_orders").doc(orderId);
    const snap = await orderRef.get();
    if (!snap.exists) {
      res.status(404).json({ error: "Order not found" });
      return;
    }

    const order = snap.data()!;
    if (order.buyerId !== user.uid && order.sellerId !== user.uid) {
      res.status(403).json({ error: "Unauthorized" });
      return;
    }

    const allowedStatuses = ["HELD_IN_ESCROW", "DELIVERED", "DISPUTED", "PAYMENT_PENDING"];
    if (!allowedStatuses.includes(order.status)) {
      res.status(409).json({ error: `Cannot refund in status ${order.status}` });
      return;
    }

    const totalMinor = Number(order.amountMinor);
    const hasSellerAccepted = Boolean(order.sellerAccepted ?? sellerAccepted);

    let resolvedScenario: string;
    let refundAmountMinor: number;
    let retainedFeeMinor: number;

    if (refundScenario === "SELLER_FAILED_OR_MISSED_DEADLINE") {
      // Seller failed or missed deadline -> 100% refund to buyer, 0% ARAH commission
      resolvedScenario = "SELLER_FAILED_OR_MISSED_DEADLINE";
      refundAmountMinor = totalMinor;
      retainedFeeMinor = 0;
    } else if (refundScenario === "BUYER_CANCEL_BEFORE_ACCEPT" || !hasSellerAccepted) {
      // Buyer cancelled before seller accepted -> 100% full refund
      resolvedScenario = "BUYER_CANCEL_BEFORE_ACCEPT";
      refundAmountMinor = totalMinor;
      retainedFeeMinor = 0;
    } else {
      // Buyer voluntarily cancelled after seller accepted/started -> 91% refund, 9% retained by ARAH
      resolvedScenario = "BUYER_VOLUNTARY_CANCEL_AFTER_ACCEPT";
      retainedFeeMinor = Math.round(totalMinor * 0.09);
      refundAmountMinor = totalMinor - retainedFeeMinor;
    }

    const gateway = getGatewayAdapter(order.currency);
    const result = await gateway.refundOrder({
      orderId,
      gatewayOrderId: order.gatewayOrderId,
      amountMinor: refundAmountMinor,
      currency: order.currency,
      reason: `${resolvedScenario}: ${reason}`,
    });

    await orderRef.update({
      status: "REFUNDED",
      gatewayRefundId: result.refundId,
      refundScenario: resolvedScenario,
      refundAmountMinor,
      retainedFeeMinor,
      gatewayFeeAbsorbedBy: "TBD_PENDING_GATEWAY_CONFIRMATION",
      refundReason: String(reason),
      refundedAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    res.status(200).json({
      status: "REFUNDED",
      refundId: result.refundId,
      refundScenario: resolvedScenario,
      refundAmountMinor,
      retainedFeeMinor,
      currency: order.currency,
    });
  } catch (err: any) {
    res.status(err?.status ?? 500).json({ error: err?.message ?? "Internal error" });
  }
});


// 4. Raise Dispute (freezes 48h auto-release)
export const raiseDispute = onRequest({ cors: true }, async (req, res) => {
  try {
    if (req.method !== "POST") {
      res.status(405).json({ error: "Method not allowed" });
      return;
    }
    const user = await verifyAuth(req);
    const { orderId, reason } = req.body ?? {};
    if (!orderId || !reason) {
      res.status(400).json({ error: "orderId and reason are required" });
      return;
    }

    const orderRef = db.collection("escrow_orders").doc(orderId);
    const snap = await orderRef.get();
    if (!snap.exists) {
      res.status(404).json({ error: "Order not found" });
      return;
    }

    const order = snap.data()!;
    if (order.buyerId !== user.uid && order.sellerId !== user.uid) {
      res.status(403).json({ error: "Unauthorized" });
      return;
    }

    await orderRef.update({
      status: "DISPUTED",
      disputeReason: String(reason),
      disputedBy: user.uid,
      disputedAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    res.status(200).json({ status: "DISPUTED" });
  } catch (err: any) {
    res.status(err?.status ?? 500).json({ error: err?.message ?? "Internal error" });
  }
});
