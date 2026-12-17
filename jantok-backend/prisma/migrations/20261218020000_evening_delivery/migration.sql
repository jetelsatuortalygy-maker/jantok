-- Evening delivery: the whole next-day ration (breakfast, lunch, dinner) is
-- delivered the evening BEFORE the service date. Slot minutes stay relative
-- to the service date's local midnight, so the evening before is negative:
-- 18:00 on the previous day = -360.
ALTER TABLE "delivery_slots" DROP CONSTRAINT "delivery_slot_time_check";
ALTER TABLE "delivery_slots" ADD CONSTRAINT "delivery_slot_time_check" CHECK (
  "start_minutes" >= -1440 AND "end_minutes" <= 1440 AND "start_minutes" < "end_minutes"
);

INSERT INTO "delivery_slots" ("code", "name", "start_minutes", "end_minutes", "status", "sort_order") VALUES
  ('EVENING_PREV_1800_2000', 'Накануне 18:00–20:00', -360, -240, 'DEMO', 1),
  ('EVENING_PREV_2000_2200', 'Накануне 20:00–22:00', -240, -120, 'DEMO', 2)
ON CONFLICT ("code") DO NOTHING;

-- Morning slots are kept for history (snapshots and FK) but no longer offered.
UPDATE "delivery_slots" SET "status" = 'RETIRED' WHERE "code" LIKE 'MORNING_%';

UPDATE "household_addresses"
SET "delivery_slot_id" = (SELECT "id" FROM "delivery_slots" WHERE "code" = 'EVENING_PREV_1800_2000')
WHERE "delivery_slot_id" IN (SELECT "id" FROM "delivery_slots" WHERE "code" LIKE 'MORNING_%')
   OR "delivery_slot_id" IS NULL;

-- Changes for a service date close at 12:00 the day before (before lunch),
-- the kitchen plan locks at 12:05 and couriers leave from 17:00.
-- Freeze limit: 10 calendar days per 30-day cycle.
INSERT INTO "cutoff_policies" (
  "version", "status", "timezone",
  "menu_minutes", "payment_minutes", "skip_minutes", "address_minutes",
  "delivery_minutes", "standalone_addon_minutes", "kitchen_lock_minutes",
  "service_days_per_cycle", "max_pause_calendar_days"
)
SELECT v.version, v.status::"business_rule_status", 'Asia/Almaty',
       720, 720, 720, 720, 720, 720, 725, 30, 10
FROM (VALUES (100, 'DEMO'), (101, 'ACTIVE')) AS v(version, status)
WHERE NOT EXISTS (SELECT 1 FROM "cutoff_policies" c WHERE c."version" = v.version);
