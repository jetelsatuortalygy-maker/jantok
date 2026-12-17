-- Refund of unused days is available during the first 3 calendar days after
-- the first delivery (before the first delivery: full refund, as before).
-- Settings are versioned: the new version becomes the only active one.
UPDATE "payment_settings" SET "active" = false WHERE "active" = true;
INSERT INTO "payment_settings" (
  "version", "active", "business_timezone", "refund_window_calendar_days",
  "renewal_notice_days", "renewal_max_attempts", "renewal_retry_delay_hours", "terms_version"
)
SELECT COALESCE(MAX("version"), 0) + 1, true, 'Asia/Almaty', 3, 3, 3, 24, 'v2-2026-12'
FROM "payment_settings";
