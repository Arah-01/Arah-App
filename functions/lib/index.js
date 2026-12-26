"use strict";
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
Object.defineProperty(exports, "__esModule", { value: true });
exports.raiseDispute = exports.refundOrder = exports.releasePayout = exports.createEscrowOrder = void 0;
const admin = __importStar(require("firebase-admin"));
const https_1 = require("firebase-functions/v2/https");
const sandboxAdapter_1 = require("./gateways/sandboxAdapter");
admin.initializeApp();
const db = admin.firestore();
// Modular factory: production mein currency/country ke hisaab se Razorpay/Stripe switch hoga
function getGatewayAdapter(_currency) {
    return new sandboxAdapter_1.SandboxGatewayAdapter();
}
async function verifyAuth(req) {
    const authHeader = req.headers.authorization || "";
    if (!authHeader.startsWith("Bearer ")) {
        throw { status: 401, message: "Missing or invalid Authorization header." };
    }
    const idToken = authHeader.slice(7);
    return admin.auth().verifyIdToken(idToken);
}
// 1. Create Escrow Order (9% fee, 91% seller payout)
exports.createEscrowOrder = (0, https_1.onRequest)({ cors: true }, async (req, res) => {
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
        const task = taskSnap.data();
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
    }
    catch (err) {
        res.status(err?.status ?? 500).json({ error: err?.message ?? "Internal error" });
    }
});
// 2. Release Payout (Buyer approval ya 48h review khatam hone par)
exports.releasePayout = (0, https_1.onRequest)({ cors: true }, async (req, res) => {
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
        const order = snap.data();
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
    }
    catch (err) {
        res.status(err?.status ?? 500).json({ error: err?.message ?? "Internal error" });
    }
});
// 3. Refund Order
exports.refundOrder = (0, https_1.onRequest)({ cors: true }, async (req, res) => {
    try {
        if (req.method !== "POST") {
            res.status(405).json({ error: "Method not allowed" });
            return;
        }
        const user = await verifyAuth(req);
        const { orderId, reason = "Task not completed" } = req.body ?? {};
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
        const order = snap.data();
        if (order.buyerId !== user.uid && order.sellerId !== user.uid) {
            res.status(403).json({ error: "Unauthorized" });
            return;
        }
        if (order.status !== "HELD_IN_ESCROW" && order.status !== "DELIVERED" && order.status !== "DISPUTED") {
            res.status(409).json({ error: `Cannot refund in status ${order.status}` });
            return;
        }
        const gateway = getGatewayAdapter(order.currency);
        const result = await gateway.refundOrder({
            orderId,
            gatewayOrderId: order.gatewayOrderId,
            amountMinor: order.amountMinor,
            currency: order.currency,
            reason,
        });
        await orderRef.update({
            status: "REFUNDED",
            gatewayRefundId: result.refundId,
            refundReason: reason,
            refundedAt: admin.firestore.FieldValue.serverTimestamp(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        res.status(200).json({ status: "REFUNDED", refundId: result.refundId });
    }
    catch (err) {
        res.status(err?.status ?? 500).json({ error: err?.message ?? "Internal error" });
    }
});
// 4. Raise Dispute (freezes 48h auto-release)
exports.raiseDispute = (0, https_1.onRequest)({ cors: true }, async (req, res) => {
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
        const order = snap.data();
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
    }
    catch (err) {
        res.status(err?.status ?? 500).json({ error: err?.message ?? "Internal error" });
    }
});
//# sourceMappingURL=index.js.map