-- Price of one meal day when the customer picks the days instead of taking the
-- 30-day subscription: 3 000 KZT for 18+, 2 000 KZT under 18.
ALTER TABLE "pricing_rule_sets"
  ADD COLUMN "adult_daily_kzt" INTEGER NOT NULL DEFAULT 3000,
  ADD COLUMN "minor_daily_kzt" INTEGER NOT NULL DEFAULT 2000,
  ADD CONSTRAINT "pricing_rule_sets_daily_check"
    CHECK ("adult_daily_kzt" > 0 AND "minor_daily_kzt" > 0);

-- Until now every purchase had exactly 30 meal days.
ALTER TABLE "price_quotes" DROP CONSTRAINT "quote_amounts_check";
ALTER TABLE "price_quotes" ADD CONSTRAINT "quote_amounts_check" CHECK (
  "service_day_count" BETWEEN 1 AND 366 AND "subtotal_kzt" >= 0 AND
  "discount_kzt" >= 0 AND "bonus_kzt" >= 0 AND "cash_kzt" >= 0 AND
  "cash_kzt" = "subtotal_kzt" - "discount_kzt" - "bonus_kzt"
);
ALTER TABLE "subscriptions" DROP CONSTRAINT "subscription_days_check";
ALTER TABLE "subscriptions" ADD CONSTRAINT "subscription_days_check" CHECK (
  "paid_service_days" >= 0 AND "current_end_date" >= "start_date"
);
