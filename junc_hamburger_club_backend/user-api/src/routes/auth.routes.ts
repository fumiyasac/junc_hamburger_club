import { Router } from 'express';
import { body } from 'express-validator';
import { register, login, refresh, logout, requestPasswordReset, confirmPasswordReset } from '../controllers/auth.controller';
import { validate } from '../middleware/validate.middleware';
import { wrapAsync } from '../lib/errors';
import { loginRateLimit, refreshRateLimit } from '../middleware/rate_limit.middleware';

const router = Router();

const registerValidation = [
  body('name').trim().notEmpty().withMessage('Name is required'),
  body('email').isEmail().withMessage('Valid email is required'),
  body('password').isLength({ min: 8 }).withMessage('Password must be at least 8 characters'),
];

const loginValidation = [
  body('email').isEmail().withMessage('Valid email is required'),
  body('password').notEmpty().withMessage('Password is required'),
];

router.post('/register', loginRateLimit, registerValidation, validate, wrapAsync(register));
router.post('/login',    loginRateLimit, loginValidation, validate, wrapAsync(login));
router.post('/refresh',  refreshRateLimit, wrapAsync(refresh));
router.post('/logout',   wrapAsync(logout));
// パスワードリセット (ログイン不可ユーザの復旧経路)。
// request は email を受けるだけなので loginRateLimit を流用 (ブルートフォース
// 的な enumeration を防ぐ)。confirm は token を持っていることが前提なので
// 別個の rate limit は付けない。
router.post('/password-reset/request', loginRateLimit, wrapAsync(requestPasswordReset));
router.post('/password-reset/confirm', wrapAsync(confirmPasswordReset));

export default router;
