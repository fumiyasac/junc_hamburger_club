// Access Token (JWT) と Refresh Token (不透明文字列) の発行 + ハッシュ化
import jwt from 'jsonwebtoken';
import { randomBytes, createHash } from 'crypto';
import { env } from '../config/env';

export interface AccessTokenPayload {
  userId: number;
  email: string;
  sid: string;  // refresh_sessions.id
}

// 一般ユーザー向けトークンの aud / iss。
// admin-api 側は "junc-admin-api" を要求するので、user トークンで admin API を
// 叩いても拒否される (多層防御)。
export const USER_AUDIENCE = 'junc-user-api';
export const USER_ISSUER = 'junc-user-api';

export function signAccessToken(payload: AccessTokenPayload): string {
  return jwt.sign(payload, env.JWT_SECRET, {
    expiresIn: env.ACCESS_TOKEN_TTL_SEC,
    algorithm: 'HS256',
    audience: USER_AUDIENCE,
    issuer: USER_ISSUER,
  });
}

export function verifyAccessToken(token: string): AccessTokenPayload {
  // algorithm を HS256 に限定 (alg:none / RS256 混同攻撃の遮断)。
  // audience / issuer が user-api のものでなければ JsonWebTokenError で拒否。
  const decoded = jwt.verify(token, env.JWT_SECRET, {
    algorithms: ['HS256'],
    audience: USER_AUDIENCE,
    issuer: USER_ISSUER,
  }) as jwt.JwtPayload & AccessTokenPayload;
  return { userId: decoded.userId, email: decoded.email, sid: decoded.sid };
}

// 不透明 Refresh Token を生成 (32 bytes = 64 hex)。
// 戻り値は {plaintext, hash}。plaintext はクライアントに返し、hash を DB 保存する。
export function generateRefreshToken(): { plaintext: string; hash: string } {
  const plaintext = randomBytes(32).toString('hex');
  return { plaintext, hash: hashToken(plaintext) };
}

export function hashToken(plaintext: string): string {
  return createHash('sha256').update(plaintext).digest('hex');
}
