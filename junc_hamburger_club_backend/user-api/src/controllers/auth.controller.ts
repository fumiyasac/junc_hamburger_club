import { Request, Response } from 'express';
import bcrypt from 'bcryptjs';
import { pool } from '../config/database';
import { UserRow } from '../types';
import { RowDataPacket } from 'mysql2';
import { AppError } from '../lib/errors';
import { signAccessToken } from '../lib/tokens';
import { env } from '../config/env';
import {
  issueNewSession, rotate, findActiveSessionByToken, revokeSession,
} from '../lib/refresh_rotation';

function clientMeta(req: Request) {
  return {
    userAgent: req.get('User-Agent')?.slice(0, 255) ?? null,
    ip: (req.ip ?? req.socket.remoteAddress ?? '').slice(0, 45) || null,
  };
}

function authPayload(
  user: { id: number; name: string; email: string; profile_image_url: string | null; created_at: Date | string },
  sessionId: string,
  refreshToken: string,
  refreshExpiresAtMs: number,
) {
  const accessToken = signAccessToken({ userId: user.id, email: user.email, sid: sessionId });
  return {
    accessToken,
    refreshToken,
    accessTokenExpiresIn: env.ACCESS_TOKEN_TTL_SEC,
    refreshTokenExpiresIn: Math.floor((refreshExpiresAtMs - Date.now()) / 1000),
    user: {
      id: String(user.id),
      name: user.name,
      email: user.email,
      profileImageUrl: user.profile_image_url,
      createdAt: user.created_at,
    },
  };
}

export async function register(req: Request, res: Response): Promise<void> {
  const { name, email, password } = req.body as { name: string; email: string; password: string };

  const [existing] = await pool.query<RowDataPacket[]>(
    'SELECT id FROM users WHERE email = ?',
    [email],
  );
  if (existing.length > 0) {
    throw new AppError('USER_EMAIL_IN_USE', 'このメールアドレスは既に登録されています', 409);
  }

  const passwordHash = await bcrypt.hash(password, 12);
  const [result] = await pool.query(
    'INSERT INTO users (name, email, password_hash) VALUES (?, ?, ?)',
    [name, email, passwordHash],
  );
  const userId = (result as { insertId: number }).insertId;

  const session = await issueNewSession(pool, userId, clientMeta(req));
  res.status(201).json({
    success: true,
    data: authPayload(
      { id: userId, name, email, profile_image_url: null, created_at: new Date() },
      session.sessionId, session.refreshToken, session.expiresAtMs,
    ),
  });
}

export async function login(req: Request, res: Response): Promise<void> {
  const { email, password } = req.body as { email: string; password: string };

  const [rows] = await pool.query<RowDataPacket[]>(
    'SELECT * FROM users WHERE email = ? AND is_active = 1',
    [email],
  );
  const user = rows[0] as UserRow | undefined;

  if (!user || !(await bcrypt.compare(password, user.password_hash))) {
    throw new AppError('USER_LOGIN_FAILED', 'メールアドレスまたはパスワードが違います', 401);
  }

  const session = await issueNewSession(pool, user.id, clientMeta(req));
  res.json({
    success: true,
    data: authPayload(user, session.sessionId, session.refreshToken, session.expiresAtMs),
  });
}

const REFRESH_TOKEN_FORMAT = /^[0-9a-f]{64}$/;

// POST /auth/refresh
export async function refresh(req: Request, res: Response): Promise<void> {
  const { refreshToken } = req.body as { refreshToken?: string };
  if (!refreshToken || typeof refreshToken !== 'string' || !REFRESH_TOKEN_FORMAT.test(refreshToken)) {
    throw new AppError('VALIDATION_FAILED', 'refreshToken が不正です', 400, {
      issues: [{ field: 'refreshToken', message: 'required 64-hex string' }],
    });
  }

  const result = await rotate(pool, refreshToken, clientMeta(req));
  if (!result.ok) {
    const map = {
      TOKEN_INVALID: () => new AppError('TOKEN_INVALID', '認証トークンが不正です', 401),
      TOKEN_EXPIRED: () => new AppError('TOKEN_EXPIRED', 'トークンの有効期限が切れています', 401),
      TOKEN_REUSE_DETECTED: () =>
        new AppError('TOKEN_REUSE_DETECTED', 'トークンの再利用を検知したため全セッションを失効しました', 401),
    };
    throw map[result.code]();
  }

  // ユーザー情報を取り直し、is_active 確認
  const [urows] = await pool.query<RowDataPacket[]>(
    'SELECT id, name, email, profile_image_url, is_active, created_at FROM users WHERE id = (SELECT user_id FROM refresh_sessions WHERE id = ?)',
    [result.sessionId],
  );
  if (urows.length === 0 || !urows[0]['is_active']) {
    throw new AppError('USER_DEACTIVATED', 'アカウントが無効化されています', 401);
  }
  const u = urows[0] as RowDataPacket;

  res.json({
    success: true,
    data: authPayload(
      {
        id: u['id'] as number,
        name: u['name'] as string,
        email: u['email'] as string,
        profile_image_url: u['profile_image_url'] as string | null,
        created_at: u['created_at'] as Date,
      },
      result.sessionId,
      result.refreshToken,
      result.expiresAtMs,
    ),
  });
}

// POST /auth/logout
export async function logout(req: Request, res: Response): Promise<void> {
  const { refreshToken } = req.body as { refreshToken?: string };
  if (!refreshToken || typeof refreshToken !== 'string' || !REFRESH_TOKEN_FORMAT.test(refreshToken)) {
    // idempotent: 不正なトークンでも 200 で返す (情報漏洩を避ける)
    res.json({ success: true });
    return;
  }
  const session = await findActiveSessionByToken(pool, refreshToken);
  if (session) {
    await revokeSession(pool, session.sessionId, 'LOGOUT');
  }
  res.json({ success: true });
}

// ─── パスワードリセット ───────────────────────────────────────────
// 既存は `/users/me/password` (旧パスワード必須) だけで、ログイン不可の
// ユーザが復旧する手段が無かった。この 2 本でカバー:
//
//   POST /auth/password-reset/request  email だけ受け取り token を発行
//   POST /auth/password-reset/confirm  token + newPassword で更新
//
// 設計方針:
// - email の存在有無で挙動を変えない (enumeration 防止)。request は常に
//   `{success: true}` を返し、存在する場合だけ password_reset_tokens を
//   作成する
// - デモ運用のためメール送信は実装せず、代わりに `.env.SMTP_ENABLED !==
//   true` のときだけ response に `resetToken` を含める (本番互換のため
//   環境変数で分岐)
// - token は 48 byte random (base64url) を発行し、DB には sha256 ハッシュ
//   のみ保存 (refresh_sessions と同じ方針)
// - 有効期限 30 分、1 回使い切り (used_at)
// - confirm 成功時は該当ユーザの全 refresh_sessions を失効
//   (= 全端末ログアウト)。パスワード変更時の既定動作と揃える

const PASSWORD_RESET_TOKEN_TTL_MS = 30 * 60 * 1000;
const PASSWORD_RESET_TOKEN_FORMAT = /^[A-Za-z0-9_-]{32,128}$/;

function sha256Hex(s: string): string {
  return require('crypto').createHash('sha256').update(s).digest('hex');
}

// POST /auth/password-reset/request
export async function requestPasswordReset(req: Request, res: Response): Promise<void> {
  const { email } = (req.body ?? {}) as { email?: unknown };
  if (typeof email !== 'string' || !/^[^@\s]+@[^@\s]+$/.test(email)) {
    throw new AppError('VALIDATION_FAILED', 'email は必須です', 400, {
      issues: [{ field: 'email', message: 'required' }],
    });
  }

  const [rows] = await pool.query<RowDataPacket[]>(
    'SELECT id FROM users WHERE email = ? AND is_active = 1',
    [email],
  );

  // enumeration 防止: 存在しなくても 200 を返す。存在する場合だけ token を発行。
  let resetToken: string | null = null;
  if (rows.length > 0) {
    const userId = rows[0]['id'] as number;
    const raw = require('crypto').randomBytes(48).toString('base64url');
    const hash = sha256Hex(raw);
    const expiresAt = new Date(Date.now() + PASSWORD_RESET_TOKEN_TTL_MS);
    await pool.query(
      'INSERT INTO password_reset_tokens (user_id, token_hash, expires_at) VALUES (?, ?, ?)',
      [userId, hash, expiresAt],
    );
    resetToken = raw;
  }

  // 本番相当 (SMTP_ENABLED=true) のときは resetToken を返さず、サーバー側
  // だけで「ユーザにメール送信した」体にする。デモ環境では画面にそのまま
  // 表示して confirm 画面に貼ってもらう UX。
  const smtpEnabled = (process.env.SMTP_ENABLED ?? '').toLowerCase() === 'true';
  res.json({
    success: true,
    data: smtpEnabled
      ? { message: 'reset link has been emailed' }
      : { message: 'reset token issued (demo mode: token exposed)', resetToken },
  });
}

// POST /auth/password-reset/confirm
export async function confirmPasswordReset(req: Request, res: Response): Promise<void> {
  const { token, newPassword } = (req.body ?? {}) as { token?: unknown; newPassword?: unknown };
  if (typeof token !== 'string' || !PASSWORD_RESET_TOKEN_FORMAT.test(token)) {
    throw new AppError('VALIDATION_FAILED', 'token は必須です', 400, {
      issues: [{ field: 'token', message: 'required 32-128 chars base64url' }],
    });
  }
  if (typeof newPassword !== 'string' || newPassword.length < 8) {
    throw new AppError('VALIDATION_FAILED', 'newPassword は 8 文字以上', 400, {
      issues: [{ field: 'newPassword', message: 'min length 8' }],
    });
  }

  const hash = sha256Hex(token);
  const [tokenRows] = await pool.query<RowDataPacket[]>(
    'SELECT id, user_id, expires_at, used_at FROM password_reset_tokens WHERE token_hash = ?',
    [hash],
  );
  if (tokenRows.length === 0) {
    throw new AppError('PASSWORD_RESET_TOKEN_INVALID', 'リセットトークンが無効です', 400);
  }
  const row = tokenRows[0];
  if (row['used_at'] != null) {
    throw new AppError('PASSWORD_RESET_TOKEN_INVALID', 'このリセットトークンは使用済みです', 400);
  }
  if (new Date(row['expires_at'] as string).getTime() < Date.now()) {
    throw new AppError('PASSWORD_RESET_TOKEN_EXPIRED', 'リセットトークンの有効期限が切れています', 400);
  }

  const userId = row['user_id'] as number;
  const bcrypt = (await import('bcryptjs')).default;
  const passwordHash = await bcrypt.hash(newPassword, 12);

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    await conn.query(
      'UPDATE users SET password_hash = ?, updated_at = CURRENT_TIMESTAMP WHERE id = ?',
      [passwordHash, userId],
    );
    await conn.query(
      'UPDATE password_reset_tokens SET used_at = CURRENT_TIMESTAMP WHERE id = ?',
      [row['id']],
    );
    // パスワード変更時は全セッション失効 (既存の変更フローと同じ方針)
    await conn.query(
      "UPDATE refresh_sessions SET revoked_at = CURRENT_TIMESTAMP, revoked_reason = 'PASSWORD_CHANGED' WHERE user_id = ? AND revoked_at IS NULL",
      [userId],
    );
    await conn.commit();
  } catch (e) {
    await conn.rollback();
    throw e;
  } finally {
    conn.release();
  }

  res.json({ success: true, data: { message: 'password has been reset' } });
}
