import { createCipheriv, createDecipheriv, createHmac, randomBytes, timingSafeEqual } from 'node:crypto';
import { config } from '../config.js';

const key = () => Buffer.from(config.idEncryptionKey, 'hex');

/** AES-256-GCM: iv(12) | tag(16) | ciphertext. */
export function encrypt(buf) {
  const iv = randomBytes(12);
  const c = createCipheriv('aes-256-gcm', key(), iv);
  const enc = Buffer.concat([c.update(buf), c.final()]);
  return Buffer.concat([iv, c.getAuthTag(), enc]);
}

export function decrypt(blob) {
  const b = Buffer.from(blob);
  const d = createDecipheriv('aes-256-gcm', key(), b.subarray(0, 12));
  d.setAuthTag(b.subarray(12, 28));
  return Buffer.concat([d.update(b.subarray(28)), d.final()]);
}

export const maskId = (type, number) => (type === 'aadhaar' ? `XXXX XXXX ${number.slice(-4)}` : number);

export function signUrl(path, now = Date.now()) {
  const exp = Math.floor(now / 1000) + config.signedUrlTtlSec;
  const sig = createHmac('sha256', config.urlSigningSecret).update(`${path}:${exp}`).digest('hex');
  return `${path}?exp=${exp}&sig=${sig}`;
}

export function verifySignedUrl(path, exp, sig, now = Date.now()) {
  if (!exp || !sig || Number(exp) < now / 1000) return false;
  const want = createHmac('sha256', config.urlSigningSecret).update(`${path}:${exp}`).digest();
  const got = Buffer.from(sig, 'hex');
  return got.length === want.length && timingSafeEqual(got, want);
}

export const token = () => randomBytes(18).toString('base64url');

export function hmacOk(secret, body, sigHex) {
  if (!sigHex) return false;
  const want = createHmac('sha256', secret).update(body).digest();
  const got = Buffer.from(String(sigHex).replace(/^sha256=/, ''), 'hex');
  return got.length === want.length && timingSafeEqual(got, want);
}
