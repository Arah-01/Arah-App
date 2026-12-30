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

// 3. Refund Order (Policy-aware + Firestore transaction safety+ 3 different refund scenarios)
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

    if (!orderId || typeof orderId !== "string") {
      res.status(400).json({ error: "orderId is required" });
      return;
    }

    const orderRef = db.collection("escrow_orders").doc(orderId);
    const allowedStatuses = [
      "HELD_IN_ESCROW",
      "DELIVERED",
      "DISPUTED",
      "PAYMENT_PENDING",
    ];

    // Step 1: Atomic lock & refund calculation inside Firestore transaction
    const txResult = await db.runTransaction(async (tx) => {
      const snap = await tx.get(orderRef);
      if (!snap.exists) {
        throw Object.assign(new Error("Order not found"), { status: 404 });
      }

      const order = snap.data()!;
      if (order.buyerId !== user.uid && order.sellerId !== user.uid) {
        throw Object.assign(new Error("Unauthorized"), { status: 403 });
      }

      if (order.status === "REFUNDED") {
        throw Object.assign(new Error("Order is already refunded"), { status: 409 });
      }

      if (order.refundInProgress === true) {
        throw Object.assign(new Error("Refund already in progress"), { status: 409 });
      }

      if (!allowedStatuses.includes(order.status)) {
        throw Object.assign(
          new Error(`Cannot refund in status ${order.status}`),
          { status: 409 }
        );
      }

      const totalMinor = Number(order.amountMinor);
      if (!Number.isFinite(totalMinor) || totalMinor <= 0) {
        throw Object.assign(new Error("Invalid order amountMinor"), { status: 400 });
      }

      const hasSellerAccepted = Boolean(order.sellerAccepted ?? sellerAccepted);

      let resolvedScenario: string;
      let refundAmountMinor: number;
      let retainedFeeMinor: number;

      if (refundScenario === "SELLER_FAILED_OR_MISSED_DEADLINE") {
        resolvedScenario = "SELLER_FAILED_OR_MISSED_DEADLINE";
        refundAmountMinor = totalMinor;
        retainedFeeMinor = 0;
      } else if (
        refundScenario === "BUYER_CANCEL_BEFORE_ACCEPT" ||
        !hasSellerAccepted
      ) {
        resolvedScenario = "BUYER_CANCEL_BEFORE_ACCEPT";
        refundAmountMinor = totalMinor;
        retainedFeeMinor = 0;
      } else {
        resolvedScenario = "BUYER_VOLUNTARY_CANCEL_AFTER_ACCEPT";
        retainedFeeMinor = Math.round(totalMinor * 0.09);
        refundAmountMinor = totalMinor - retainedFeeMinor;
      }

      tx.update(orderRef, {
        refundInProgress: true,
        refundRequestedBy: user.uid,
        refundScenario: resolvedScenario,
        refundAmountMinor,
        retainedFeeMinor,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return {
        order,
        resolvedScenario,
        refundAmountMinor,
        retainedFeeMinor,
      };
    });

    // Step 2: External gateway refund outside transaction retry loop
    const gateway = getGatewayAdapter(txResult.order.currency);
    let gatewayResult: { refundId: string };

    try {
      gatewayResult = await gateway.refundOrder({
        orderId,
        gatewayOrderId: txResult.order.gatewayOrderId,
        amountMinor: txResult.refundAmountMinor,
        currency: txResult.order.currency,
        reason: `${txResult.resolvedScenario}: ${reason}`,
      });
    } catch (gatewayErr: any) {
      await orderRef.update({
        refundInProgress: false,
        lastRefundError: gatewayErr?.message ?? "Gateway refund failed",
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      throw gatewayErr;
    }

    // Step 3: Finalize order status atomically
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(orderRef);
      if (!snap.exists) return;

      tx.update(orderRef, {
        status: "REFUNDED",
        refundInProgress: false,
        gatewayRefundId: gatewayResult.refundId,
        refundScenario: txResult.resolvedScenario,
        refundAmountMinor: txResult.refundAmountMinor,
        retainedFeeMinor: txResult.retainedFeeMinor,
        gatewayFeeAbsorbedBy: "TBD_PENDING_GATEWAY_CONFIRMATION",
        refundReason: String(reason),
        refundedAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    res.status(200).json({
      status: "REFUNDED",
      refundId: gatewayResult.refundId,
      refundScenario: txResult.resolvedScenario,
      refundAmountMinor: txResult.refundAmountMinor,
      retainedFeeMinor: txResult.retainedFeeMinor,
      currency: txResult.order.currency,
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
