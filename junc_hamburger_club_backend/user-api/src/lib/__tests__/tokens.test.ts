// Access token / Refresh token の発行とハッシュ化のみの純粋関数テスト。
// (DB を使う rotation の統合テストは jest-integration or curl E2E でカバー)
process.env.JWT_SECRET = 'test_secret_at_least_32_chars_long_xxxx';

import jwt from 'jsonwebtoken';
import {
  signAccessToken,
  verifyAccessToken,
  generateRefreshToken,
  hashToken,
  USER_AUDIENCE,
  USER_ISSUER,
} from '../tokens';

describe('access token', () => {
  test('sign/verify round trip', () => {
    const token = signAccessToken({ userId: 1, email: 'a@b.com', sid: 'abc' });
    const p = verifyAccessToken(token);
    expect(p.userId).toBe(1);
    expect(p.email).toBe('a@b.com');
    expect(p.sid).toBe('abc');
  });
  test('tampered token fails verify', () => {
    const token = signAccessToken({ userId: 1, email: 'a@b.com', sid: 'abc' });
    const tampered = token.slice(0, -4) + 'xxxx';
    expect(() => verifyAccessToken(tampered)).toThrow();
  });
  test('issued token carries aud / iss / alg HS256', () => {
    const token = signAccessToken({ userId: 1, email: 'a@b.com', sid: 'abc' });
    const decoded = jwt.decode(token, { complete: true }) as jwt.Jwt | null;
    expect(decoded).not.toBeNull();
    expect(decoded!.header.alg).toBe('HS256');
    expect(decoded!.payload).toMatchObject({
      aud: USER_AUDIENCE,
      iss: USER_ISSUER,
    });
  });
  test('verify rejects token with mismatched audience (admin-api aud)', () => {
    // 同じ秘密鍵で署名しても aud が異なるトークンは拒否される。
    // (user-api の JWT_SECRET が admin-api のそれと一致しても、
    //  admin 側は "junc-admin-api" aud を要求するので侵入経路にはならない)
    const foreign = jwt.sign({ userId: 9 }, process.env.JWT_SECRET!, {
      algorithm: 'HS256',
      audience: 'junc-admin-api',
      issuer: 'junc-admin-api',
      expiresIn: 60,
    });
    expect(() => verifyAccessToken(foreign)).toThrow();
  });
  test('verify rejects token with alg:none', () => {
    const unsigned = jwt.sign(
      { userId: 1, email: 'a@b.com', sid: 'abc', aud: USER_AUDIENCE, iss: USER_ISSUER },
      '',
      { algorithm: 'none' as unknown as jwt.Algorithm },
    );
    expect(() => verifyAccessToken(unsigned)).toThrow();
  });
  test('verify rejects legacy token without aud / iss', () => {
    const legacy = jwt.sign({ userId: 1, email: 'a@b.com', sid: 'abc' }, process.env.JWT_SECRET!, {
      algorithm: 'HS256',
      expiresIn: 60,
    });
    expect(() => verifyAccessToken(legacy)).toThrow();
  });
});

describe('refresh token', () => {
  test('generateRefreshToken returns 64-hex plaintext + 64-hex hash', () => {
    const { plaintext, hash } = generateRefreshToken();
    expect(plaintext).toMatch(/^[0-9a-f]{64}$/);
    expect(hash).toMatch(/^[0-9a-f]{64}$/);
    expect(plaintext).not.toBe(hash);
  });
  test('two generations are different', () => {
    const a = generateRefreshToken();
    const b = generateRefreshToken();
    expect(a.plaintext).not.toBe(b.plaintext);
  });
  test('hashToken is deterministic', () => {
    expect(hashToken('abc')).toBe(hashToken('abc'));
    expect(hashToken('abc')).not.toBe(hashToken('abd'));
  });
});
