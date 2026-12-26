import { Router } from 'express';
import { authenticate } from '../middleware/auth.middleware';
import { createOrder, getOrders, getOrderById, getCurrentOrder, cancelOrder, previewOrder } from '../controllers/order.controller';
import { wrapAsync } from '../lib/errors';
import { idempotency } from '../middleware/idempotency.middleware';

const router = Router();

router.use(authenticate);

router.post('/', wrapAsync(idempotency), wrapAsync(createOrder));
router.post('/preview', wrapAsync(previewOrder));
router.get('/', wrapAsync(getOrders));
// 注意: `/current` は `/:orderId` より **前に** 定義すること (順序依存)
router.get('/current', wrapAsync(getCurrentOrder));
router.get('/:orderId', wrapAsync(getOrderById));
router.put('/:orderId/cancel', wrapAsync(cancelOrder));

export default router;
