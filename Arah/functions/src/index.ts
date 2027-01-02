import * as crypto from "crypto";
import * as admin from "firebase-admin";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { onRequest } from "firebase-functions/v2/https";
import { SandboxGatewayAdapter } from "./gateways/sandboxAdapter";
import { PaymentGatewayAdapter } from "./gateways/types";
import { onCall, HttpsError } from "firebase-functions/v2/https";

admin.initializeApp();
const db = admin.firestore();

type EscrowStatus =
  | "PAYMENT_PENDING"
  | "HELD_IN_ESCROW"
  | "DELIVERED"
  | "DISPUTED"
  | "COMPLETED_RELEASED"
  | "REFUNDED";

type RefundScenario =
  | "BEFORE_SELLER_ACCEPTANCE"
  | "AFTER_SELLER_ACCEPTANCE"
  | "ADMIN_DISPUTE_RESOLUTION";

// Pending Stage 2 items (explicitly tracked until implemented & wired):
// - PENDING: verified payment webhook handler (paymentWebhook)
// - PENDING: delivery confirmation step (markDelivered)
// - PENDING: 48-hour auto-release scheduled function (autoReleaseEscrowOrders)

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

function isAdminUser(decoded: admin.auth.DecodedIdToken): boolean {
  return decoded.admin === true || (decoded as any).role === "admin";
}

function normalizeIdempotencyKey(raw: unknown, fallbackPrefix: string): string {
  if (typeof raw === "string" && raw.trim().length >= 6) {
    return `${fallbackPrefix}:${raw.trim().slice(0, 120)}`;
  }
  throw { status: 400, message: "Valid idempotencyKey is required." };
}

function resolveRefundScenario(
  order: FirebaseFirestore.DocumentData,
  callerIsAdmin: boolean
): RefundScenario {
  if (order.status === "DISPUTED") {
    if (!callerIsAdmin) {
      throw {
        status: 403,
        message: "Disputed orders can only be refunded/resolved by an admin.",
      };
    }
    return "ADMIN_DISPUTE_RESOLUTION";
  }

  const sellerAccepted = Boolean(order.sellerAccepted);
  return sellerAccepted
    ? "AFTER_SELLER_ACCEPTANCE"
    : "BEFORE_SELLER_ACCEPTANCE";
}

// 1. Create Escrow Order (9% fee, 91% seller payout; buyer, price, currency from tasks/{taskId})
export const createEscrowOrder = onRequest({ cors: true }, async (req, res) => {
  try {
    if (req.method !== "POST") {
      res.status(405).json({ error: "Method not allowed" });
      return;
    }

    const user = await verifyAuth(req);
    const { taskId, idempotencyKey } = req.body ?? {};
    if (!taskId || typeof taskId !== "string") {
      res.status(400).json({ error: "taskId is required" });
      return;
    }
    const idemKey = normalizeIdempotencyKey(idempotencyKey, "create_order");

    const taskSnap = await db.collection("tasks").doc(taskId).get();
    if (!taskSnap.exists) {
      res.status(404).json({ error: "Task not found" });
      return;
    }

    const task = taskSnap.data()!;
    const buyerId = String(task.buyerId ?? task.createdBy ?? "");
    const sellerId = String(task.sellerId ?? task.assignedTo ?? "");
    const amountMinor = Number(task.priceMinor);
    const currency = String(task.currency ?? "USD").trim().toUpperCase();

    if (!buyerId || !sellerId) {
      res.status(400).json({ error: "Task missing buyer or seller record" });
      return;
    }
    if (buyerId !== user.uid) {
      res.status(403).json({ error: "Only the task buyer can create an escrow order" });
      return;
    }
    if (!Number.isInteger(amountMinor) || amountMinor <= 0) {
      res.status(400).json({ error: "Invalid task priceMinor" });
      return;
    }
    if (!/^[A-Z]{3}$/.test(currency)) {
      res.status(400).json({ error: "Invalid task currency" });
      return;
    }

    const idemRef = db.collection("idempotency_keys").doc(idemKey);
    const existingIdem = await idemRef.get();
    if (existingIdem.exists) {
      const cached = existingIdem.data()!;
      res.status(200).json({ ...cached.response, idempotentReplay: true });
      return;
    }

    const platformFeeMinor = Math.round(amountMinor * 0.09);
    const sellerPayoutMinor = amountMinor - platformFeeMinor;
    const acceptedValues = ["ACCEPTED", "accepted", "in_progress"];
    const sellerAccepted =
      task.sellerAccepted === true ||
      acceptedValues.includes(String(task.sellerAccepted || "")) ||
      acceptedValues.includes(String(task.status || ""));

    const orderRef = db.collection("escrow_orders").doc();
    const gateway = getGatewayAdapter(currency);
    const gwOrder = await gateway.createOrder({
      orderId: orderRef.id,
      taskId,
      amountMinor,
      currency,
      buyerId,
      sellerId,
    });

    const responsePayload = {
      orderId: orderRef.id,
      gatewayOrderId: gwOrder.gatewayOrderId,
      amountMinor,
      platformFeeMinor,
      sellerPayoutMinor,
      currency,
      buyerId,
      sellerId,
      status: "PAYMENT_PENDING" as EscrowStatus,
    };

    await db.runTransaction(async (tx) => {
      const idemDoc = await tx.get(idemRef);
      if (idemDoc.exists) {
        return;
      }

      tx.set(orderRef, {
        taskId,
        buyerId,
        sellerId,
        currency,
        amountMinor,
        platformFeeMinor,
        sellerPayoutMinor,
        sellerAccepted,
        status: "PAYMENT_PENDING" as EscrowStatus,
        lockState: "UNLOCKED",
        gatewayName: gwOrder.gatewayName,
        gatewayOrderId: gwOrder.gatewayOrderId,
        pendingCapabilities: {
          verifiedPaymentWebhook: "PENDING",
          deliveryStep: "PENDING",
          autoRelease48hScheduler: "PENDING",
        },
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      tx.set(idemRef, {
        operation: "createEscrowOrder",
        orderId: orderRef.id,
        response: responsePayload,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    res.status(200).json(responsePayload);
  } catch (err: any) {
    res.status(err?.status ?? 500).json({ error: err?.message ?? "Internal error" });
  }
});

// 2. Release Payout (Transaction-locked + idempotent)
export const releasePayout = onRequest({ cors: true }, async (req, res) => {
  try {
    if (req.method !== "POST") {
      res.status(405).json({ error: "Method not allowed" });
      return;
    }

    const user = await verifyAuth(req);
    const { orderId, idempotencyKey } = req.body ?? {};
    if (!orderId || typeof orderId !== "string") {
      res.status(400).json({ error: "orderId is required" });
      return;
    }
    const idemKey = normalizeIdempotencyKey(idempotencyKey, `release:${orderId}`);

    const orderRef = db.collection("escrow_orders").doc(orderId);
    const idemRef = db.collection("idempotency_keys").doc(idemKey);

    const txState = await db.runTransaction(async (tx) => {
      const idemSnap = await tx.get(idemRef);
      if (idemSnap.exists) {
        return { replay: true, data: idemSnap.data()!.response };
      }

      const snap = await tx.get(orderRef);
      if (!snap.exists) {
        throw { status: 404, message: "Order not found" };
      }

      const order = snap.data()!;
      if (order.buyerId !== user.uid && !isAdminUser(user)) {
        throw { status: 403, message: "Only the buyer or admin can release payout" };
      }
      if (order.status === "COMPLETED_RELEASED") {
        throw { status: 409, message: "Order payout is already released" };
      }
      if (order.status === "DISPUTED") {
        throw { status: 409, message: "Disputed order cannot be released directly" };
      }
      if (order.status !== "HELD_IN_ESCROW" && order.status !== "DELIVERED") {
        throw { status: 409, message: `Cannot release in status ${order.status}` };
      }
      if (order.lockState === "PROCESSING") {
        throw { status: 409, message: "Order settlement is currently locked" };
      }

      tx.update(orderRef, {
        lockState: "PROCESSING",
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return { replay: false, order };
    });

    if (txState.replay) {
      res.status(200).json({ ...txState.data, idempotentReplay: true });
      return;
    }

    const order = txState.order!;
    const gateway = getGatewayAdapter(order.currency);

    let result;
    try {
      result = await gateway.releasePayout({
        orderId,
        gatewayOrderId: order.gatewayOrderId,
        sellerId: order.sellerId,
        sellerPayoutMinor: order.sellerPayoutMinor,
        platformFeeMinor: order.platformFeeMinor,
        currency: order.currency,
      });
    } catch (gwErr) {
      await orderRef.update({
        lockState: "UNLOCKED",
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      throw gwErr;
    }

    const responsePayload = {
      status: "COMPLETED_RELEASED" as EscrowStatus,
      transferId: result.transferId,
    };

    await db.runTransaction(async (tx) => {
      const freshSnap = await tx.get(orderRef);
      if (!freshSnap.exists) {
        throw { status: 404, message: "Order not found" };
      }
      const fresh = freshSnap.data()!;
      if (fresh.status === "COMPLETED_RELEASED") {
        return;
      }

      tx.update(orderRef, {
        status: "COMPLETED_RELEASED" as EscrowStatus,
        lockState: "COMPLETED",
        gatewayTransferId: result.transferId,
        releasedBy: user.uid,
        releasedAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      tx.set(idemRef, {
        operation: "releasePayout",
        orderId,
        response: responsePayload,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    res.status(200).json(responsePayload);
  } catch (err: any) {
    res.status(err?.status ?? 500).json({ error: err?.message ?? "Internal error" });
  }
});

// 3. Refund Order (Server-decided scenario & seller acceptance; admin-only for DISPUTED)
export const refundOrder = onRequest({ cors: true }, async (req, res) => {
  try {
    if (req.method !== "POST") {
      res.status(405).json({ error: "Method not allowed" });
      return;
    }

    const user = await verifyAuth(req);
    const { orderId, reason = "Task not completed", idempotencyKey } = req.body ?? {};
    if (!orderId || typeof orderId !== "string") {
      res.status(400).json({ error: "orderId is required" });
      return;
    }
    const idemKey = normalizeIdempotencyKey(idempotencyKey, `refund:${orderId}`);

    const orderRef = db.collection("escrow_orders").doc(orderId);
    const idemRef = db.collection("idempotency_keys").doc(idemKey);
    const callerIsAdmin = isAdminUser(user);

    const txState = await db.runTransaction(async (tx) => {
      const idemSnap = await tx.get(idemRef);
      if (idemSnap.exists) {
        return { replay: true, data: idemSnap.data()!.response };
      }

      const snap = await tx.get(orderRef);
      if (!snap.exists) {
        throw { status: 404, message: "Order not found" };
      }

      const order = snap.data()!;
      const isParticipant = order.buyerId === user.uid || order.sellerId === user.uid;
      if (!isParticipant && !callerIsAdmin) {
        throw { status: 403, message: "Unauthorized" };
      }

      const allowedStatuses: EscrowStatus[] = [
        "HELD_IN_ESCROW",
        "DELIVERED",
        "DISPUTED",
      ];
      if (!allowedStatuses.includes(order.status)) {
        throw { status: 409, message: `Cannot refund in status ${order.status}` };
      }

      const scenario = resolveRefundScenario(order, callerIsAdmin);

      // Seller-initiated refunds are only allowed before seller acceptance
      if (
        user.uid === order.sellerId &&
        !callerIsAdmin &&
        scenario !== "BEFORE_SELLER_ACCEPTANCE"
      ) {
        throw {
          status: 403,
          message: "Seller cannot initiate refund after accepting task",
        };
      }

      if (order.lockState === "PROCESSING") {
        throw { status: 409, message: "Order settlement is currently locked" };
      }

      tx.update(orderRef, {
        lockState: "PROCESSING",
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return { replay: false, order, scenario };
    });

    if (txState.replay) {
      res.status(200).json({ ...txState.data, idempotentReplay: true });
      return;
    }

    const order = txState.order!;
    const scenario = txState.scenario!;
    const gateway = getGatewayAdapter(order.currency);

    let result;
    try {
      result = await gateway.refundOrder({
        orderId,
        gatewayOrderId: order.gatewayOrderId,
        amountMinor: order.amountMinor,
        currency: order.currency,
        reason: String(reason),
      });
    } catch (gwErr) {
      await orderRef.update({
        lockState: "UNLOCKED",
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      throw gwErr;
    }

    const responsePayload = {
      status: "REFUNDED" as EscrowStatus,
      refundId: result.refundId,
      scenario,
    };

    await db.runTransaction(async (tx) => {
      const freshSnap = await tx.get(orderRef);
      if (!freshSnap.exists) {
        throw { status: 404, message: "Order not found" };
      }
      const fresh = freshSnap.data()!;
      if (fresh.status === "REFUNDED") {
        return;
      }

      tx.update(orderRef, {
        status: "REFUNDED" as EscrowStatus,
        lockState: "COMPLETED",
        refundScenario: scenario,
        gatewayRefundId: result.refundId,
        refundReason: String(reason),
        refundedBy: user.uid,
        refundedAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      tx.set(idemRef, {
        operation: "refundOrder",
        orderId,
        response: responsePayload,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    res.status(200).json(responsePayload);
  } catch (err: any) {
    res.status(err?.status ?? 500).json({ error: err?.message ?? "Internal error" });
  }
});

// 4. Raise Dispute (freezes 48h auto-release; valid statuses only)
export const raiseDispute = onRequest({ cors: true }, async (req, res) => {
  try {
    if (req.method !== "POST") {
      res.status(405).json({ error: "Method not allowed" });
      return;
    }

    const user = await verifyAuth(req);
    const { orderId, reason } = req.body ?? {};
    if (!orderId || !reason || typeof reason !== "string") {
      res.status(400).json({ error: "orderId and reason are required" });
      return;
    }

    const orderRef = db.collection("escrow_orders").doc(orderId);

    await db.runTransaction(async (tx) => {
      const snap = await tx.get(orderRef);
      if (!snap.exists) {
        throw { status: 404, message: "Order not found" };
      }

      const order = snap.data()!;
      if (order.buyerId !== user.uid && order.sellerId !== user.uid) {
        throw { status: 403, message: "Unauthorized" };
      }

      const disputableStatuses: EscrowStatus[] = ["HELD_IN_ESCROW", "DELIVERED"];
      if (!disputableStatuses.includes(order.status)) {
        throw {
          status: 409,
          message: `Cannot raise dispute in status ${order.status}`,
        };
      }

      tx.update(orderRef, {
        status: "DISPUTED" as EscrowStatus,
        autoReleaseFrozen: true,
        disputeReason: reason.trim(),
        disputedBy: user.uid,
        disputedAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    res.status(200).json({ status: "DISPUTED", autoReleaseFrozen: true });
  } catch (err: any) {
    res.status(err?.status ?? 500).json({ error: err?.message ?? "Internal error" });
  }
});

export const markDelivered = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError("unauthenticated", "Authentication required.");
  }

  const { orderId, idempotencyKey, deliveryNote } = request.data as {
    orderId?: string;
    idempotencyKey?: string;
    deliveryNote?: string;
  };

  if (!orderId || !idempotencyKey) {
    throw new HttpsError(
      "invalid-argument",
      "orderId and idempotencyKey are required."
    );
  }

  const orderRef = db.collection("escrow_orders").doc(orderId);
  const idemRef = db.collection("idempotency_keys").doc(`deliver_${idempotencyKey}`);

  const result = await db.runTransaction(async (tx) => {
    const idemSnap = await tx.get(idemRef);
    if (idemSnap.exists) {
      return { alreadyProcessed: true, orderId, status: "delivered" };
    }

    const orderSnap = await tx.get(orderRef);
    if (!orderSnap.exists) {
      throw new HttpsError("not-found", "Escrow order not found.");
    }

    const order = orderSnap.data()!;

    // Only the seller can mark the order as delivered
    if (order.sellerId !== uid) {
      throw new HttpsError(
        "permission-denied",
        "Only the seller can mark this order as delivered."
      );
    }

    // Allow delivery only from valid active/funded states
    const allowedStatuses = ["funded", "accepted", "in_progress"];
    if (!allowedStatuses.includes(order.status)) {
      throw new HttpsError(
        "failed-precondition",
        `Cannot mark delivered from status: ${order.status}`
      );
    }

    const now = admin.firestore.Timestamp.now();
    const autoReleaseAt = admin.firestore.Timestamp.fromMillis(
      now.toMillis() + 48 * 60 * 60 * 1000
    );

    tx.update(orderRef, {
      status: "delivered",
      deliveredAt: now,
      autoReleaseAt,
      deliveryNote: deliveryNote?.trim() || null,
      updatedAt: now,
    });

    tx.set(idemRef, {
      action: "markDelivered",
      orderId,
      uid,
      createdAt: now,
    });

    return {
      alreadyProcessed: false,
      orderId,
      status: "delivered",
      autoReleaseAt: autoReleaseAt.toDate().toISOString(),
    };
  });

  return result;
});

export const paymentWebhook = onRequest(async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).json({ error: "Method not allowed" });
    return;
  }

  const webhookSecret = process.env.PAYMENT_WEBHOOK_SECRET || "";
  const signature = req.header("x-webhook-signature") || "";

  // Verify HMAC-SHA256 signature against rawBody when secret is configured
  if (!webhookSecret) {
    console.error("PAYMENT_WEBHOOK_SECRET is not configured.");
    res.status(500).json({ error: "Webhook secret not configured" });
    return;
  }

  const expectedSig = crypto
    .createHmac("sha256", webhookSecret)
    .update(req.rawBody)
    .digest("hex");

  const sigBuf = Buffer.from(signature, "utf8");
  const expectedBuf = Buffer.from(expectedSig, "utf8");

  if (
    sigBuf.length !== expectedBuf.length ||
    !crypto.timingSafeEqual(sigBuf, expectedBuf)
  ) {
    res.status(401).json({ error: "Invalid webhook signature" });
    return;
  }

  const { eventId, eventType, orderId, paymentId, status } = req.body as {
    eventId?: string;
    eventType?: string;
    orderId?: string;
    paymentId?: string;
    status?: string;
  };

  if (!eventId || !orderId || !eventType) {
    res.status(400).json({ error: "eventId, orderId, and eventType are required" });
    return;
  }

  const orderRef = db.collection("escrow_orders").doc(orderId);
  const idemRef = db.collection("idempotency_keys").doc(`webhook_${eventId}`);

  try {
    const result = await db.runTransaction(async (tx) => {
      const idemSnap = await tx.get(idemRef);
      if (idemSnap.exists) {
        return { statusCode: 200, body: { received: true, duplicate: true } };
      }

      const orderSnap = await tx.get(orderRef);
      if (!orderSnap.exists) {
        return { statusCode: 404, body: { error: "Escrow order not found" } };
      }

      const order = orderSnap.data()!;
      const now = admin.firestore.Timestamp.now();

      if (eventType === "payment.captured" || eventType === "payment.succeeded") {
        if (order.status === "pending_payment" || order.status === "created") {
          tx.update(orderRef, {
            status: "funded",
            paymentId: paymentId || order.paymentId || null,
            paymentStatus: status || "captured",
            fundedAt: now,
            updatedAt: now,
          });
        }
      } else if (eventType === "payment.failed") {
        if (order.status === "pending_payment" || order.status === "created") {
          tx.update(orderRef, {
            status: "payment_failed",
            paymentId: paymentId || order.paymentId || null,
            paymentStatus: status || "failed",
            updatedAt: now,
          });
        }
      }

      tx.set(idemRef, {
        action: "paymentWebhook",
        eventId,
        eventType,
        orderId,
        createdAt: now,
      });

      return { statusCode: 200, body: { received: true, duplicate: false } };
    });

    res.status(result.statusCode).json(result.body);
  } catch (err) {
    console.error("paymentWebhook error:", err);
    res.status(500).json({ error: "Internal server error" });
  }
});

export const autoReleaseEscrowOrders = onSchedule(
  { schedule: "every 1 hours", timeZone: "UTC" },
  async () => {
    const now = admin.firestore.Timestamp.now();

    const dueSnap = await db
      .collection("escrow_orders")
      .where("status", "==", "delivered")
      .where("autoReleaseAt", "<=", now)
      .limit(50)
      .get();

    if (dueSnap.empty) {
      console.log("autoReleaseEscrowOrders: no eligible orders.");
      return;
    }

    let releasedCount = 0;

    for (const orderDoc of dueSnap.docs) {
      const orderId = orderDoc.id;
      const orderRef = orderDoc.ref;
      const idemRef = db
        .collection("idempotency_keys")
        .doc(`auto_release_${orderId}`);

      try {
        const didRelease = await db.runTransaction(async (tx) => {
          const idemSnap = await tx.get(idemRef);
          if (idemSnap.exists) {
            return false;
          }

          const freshSnap = await tx.get(orderRef);
          if (!freshSnap.exists) {
            return false;
          }

          const order = freshSnap.data()!;
          if (
            order.status !== "delivered" ||
            order.disputeStatus === "open" ||
            !order.autoReleaseAt ||
            order.autoReleaseAt.toMillis() > now.toMillis()
          ) {
            return false;
          }

          const releaseTime = admin.firestore.Timestamp.now();

          tx.update(orderRef, {
            status: "released",
            releasedAt: releaseTime,
            releaseReason: "auto_release_48h",
            updatedAt: releaseTime,
          });

          tx.set(idemRef, {
            action: "autoReleaseEscrowOrders",
            orderId,
            sellerId: order.sellerId || null,
            buyerId: order.buyerId || null,
            createdAt: releaseTime,
          });

          return true;
        });

        if (didRelease) {
          releasedCount += 1;
        }
      } catch (err) {
        console.error(`autoReleaseEscrowOrders failed for ${orderId}:`, err);
      }
    }

    console.log(
      `autoReleaseEscrowOrders completed: released ${releasedCount}/${dueSnap.size} orders.`
    );
  }
);

export const adminReleaseEscrowOrder = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError("unauthenticated", "Authentication required.");
  }

  // Verify admin custom claim
  const isAdmin = request.auth?.token?.admin === true;
  if (!isAdmin) {
    throw new HttpsError(
      "permission-denied",
      "Only admins can release disputed escrow orders."
    );
  }

  const { orderId, idempotencyKey, resolutionNote } = request.data as {
    orderId?: string;
    idempotencyKey?: string;
    resolutionNote?: string;
  };

  if (!orderId || !idempotencyKey) {
    throw new HttpsError(
      "invalid-argument",
      "orderId and idempotencyKey are required."
    );
  }

  const orderRef = db.collection("escrow_orders").doc(orderId);
  const idemRef = db
    .collection("idempotency_keys")
    .doc(`admin_release_${idempotencyKey}`);

  const result = await db.runTransaction(async (tx) => {
    const idemSnap = await tx.get(idemRef);
    if (idemSnap.exists) {
      return { alreadyProcessed: true, orderId, status: "released" };
    }

    const orderSnap = await tx.get(orderRef);
    if (!orderSnap.exists) {
      throw new HttpsError("not-found", "Escrow order not found.");
    }

    const order = orderSnap.data()!;
    const allowedStatuses = ["disputed", "delivered", "funded"];
    if (!allowedStatuses.includes(order.status)) {
      throw new HttpsError(
        "failed-precondition",
        `Cannot admin-release order from status: ${order.status}`
      );
    }

    const now = admin.firestore.Timestamp.now();

    tx.update(orderRef, {
      status: "released",
      disputeStatus: order.disputeStatus === "open" ? "resolved_released" : (order.disputeStatus || null),
      releasedAt: now,
      releaseReason: "admin_dispute_resolution",
      resolutionNote: resolutionNote?.trim() || null,
      resolvedBy: uid,
      updatedAt: now,
    });

    tx.set(idemRef, {
      action: "adminReleaseEscrowOrder",
      orderId,
      adminUid: uid,
      createdAt: now,
    });

    return {
      alreadyProcessed: false,
      orderId,
      status: "released",
      resolvedBy: uid,
    };
  });

  return result;
});
