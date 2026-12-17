// All secrets come from the environment. Nothing guest-payment related exists here by design.
export const config = {
  port: Number(process.env.PORT ?? 8080),
  dbPath: process.env.DB_PATH ?? 'tripinstays.db',
  baseUrl: process.env.BASE_URL ?? 'https://tripinstays.com',
  timeZone: process.env.OWNER_TZ ?? 'Asia/Kolkata',
  jwtSecret: process.env.JWT_SECRET ?? 'dev-secret-change-me',
  idEncryptionKey: process.env.ID_ENCRYPTION_KEY ?? '0'.repeat(64), // 32-byte hex
  urlSigningSecret: process.env.URL_SIGNING_SECRET ?? 'dev-sign',
  signedUrlTtlSec: 300,
  idRetentionDays: Number(process.env.ID_RETENTION_DAYS ?? 90),
  wa: { token: process.env.WA_TOKEN ?? '', graph: 'https://graph.facebook.com/v21.0', verifyToken: process.env.WA_VERIFY_TOKEN ?? 'dev', appSecret: process.env.WA_APP_SECRET ?? '' },
  razorpay: { keyId: process.env.RAZORPAY_KEY_ID ?? '', keySecret: process.env.RAZORPAY_KEY_SECRET ?? '', webhookSecret: process.env.RAZORPAY_WEBHOOK_SECRET ?? 'dev' },
  quietStartHour: 21,
  quietEndHour: 9,
};
