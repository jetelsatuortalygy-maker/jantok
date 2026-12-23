-- Price of one meal day when the customer picks the days instead of taking the
-- 30-day subscription: 3 000 KZT for 18+, 2 000 KZT under 18.
ALTER TABLE "pricing_rule_sets"
  ADD COLUMN "adult_daily_kzt" INTEGER NOT NULL DEFAULT 3000,
  ADD COLUMN "minor_daily_kzt" INTEGER NOT NULL DEFAULT 2000,
  ADD CONSTRAINT "pricing_rule_sets_daily_check"
    CHECK ("adult_daily_kzt" > 0 AND "minor_daily_kzt" > 0);
