-- Launch prices for 30 days: 70 000 KZT for 18+, 45 000 KZT under 18, no
-- family discounts. DEMO is used outside production and ACTIVE in production
-- (see SubscriptionService.quote). Later prices set by staff get a higher
-- version, so they win over these rows.
INSERT INTO "pricing_rule_sets" (
  "version", "status", "adult_monthly_kzt", "teen_monthly_kzt",
  "child_monthly_kzt", "infant_monthly_kzt", "second_member_discount_bps",
  "third_plus_discount_bps", "guest_day_kzt", "effective_from"
)
SELECT GREATEST((SELECT COALESCE(MAX("version"), 0) FROM "pricing_rule_sets"), 100) + v.n,
       v.status::"business_rule_status", 70000, 45000, 45000, 45000, 0, 0, 1200, now()
FROM (VALUES (1, 'DEMO'), (2, 'ACTIVE')) AS v(n, status);
