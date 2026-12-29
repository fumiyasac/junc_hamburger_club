import { Router } from 'express';
import { authenticate } from '../middleware/auth.middleware';
import { createOrder, getOrders, getOrderById, getCurrentOrder, cancelOrder, previewOrder } from '../controllers/order.controller';
import { wrapAsync } from '../lib/errors';
import { idempotency } from '../middleware/idempotency.middleware';
import { orderRateLimit } from '../middleware/rate_limit.middleware';

const router = Router();

router.use(authenticate);

// 注文作成: 60s あたり 10 件まで (ユーザーごと)。idempotency-key で重複は
// 完全防御されているが、連打による createOrder transaction (複数 INSERT +
// 行ロック) の DB 負荷を予防する。
router.post('/', orderRateLimit, wrapAsync(idempotency), wrapAsync(createOrder));
router.post('/preview', wrapAsync(previewOrder));
router.get('/', wrapAsync(getOrders));
// 注意: `/current` は `/:orderId` より **前に** 定義すること (順序依存)
router.get('/current', wrapAsync(getCurrentOrder));
router.get('/:orderId', wrapAsync(getOrderById));
router.put('/:orderId/cancel', wrapAsync(cancelOrder));

export default router;
