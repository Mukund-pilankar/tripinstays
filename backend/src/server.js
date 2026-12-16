import { buildApp } from './app.js';
import { config } from './config.js';
import { processOutbox } from './whatsapp.js';
import { runDailyJobs, runLeadJobs, runRetention, syncIcalFeeds } from './jobs.js';
import { localHour } from './domain/rules.js';

const { server, db } = buildApp();
server.listen(config.port, () => console.log(`TripInStays API on :${config.port}`));

// Scheduler: every minute lead jobs + outbox; daily jobs at 08:00 owner time; retention nightly at 02:00.
let lastDaily = '', lastNight = '';
setInterval(async () => {
  const now = new Date();
  runLeadJobs(db, now, (n) => console.log('escalate', n));
  await processOutbox(db, { now });
  if (now.getUTCMinutes() % 15 === 0) await syncIcalFeeds(db);
  const d = now.toISOString().slice(0, 10);
  if (localHour(now) === 8 && lastDaily !== d) { lastDaily = d; runDailyJobs(db, now); }
  if (localHour(now) === 2 && lastNight !== d) { lastNight = d; runRetention(db, now); }
}, 60_000);
