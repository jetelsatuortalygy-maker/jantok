-- Demo dishes, the demo snack, the demo promo code and the demo customers are
-- no longer seeded. Rows that past orders may point to are switched off, not
-- deleted.
DELETE FROM "published_menu_options" o
USING "meals" m
WHERE o."meal_id" = m."id"
  AND m."code" LIKE 'DEMO\_%'
  AND NOT EXISTS (
    SELECT 1 FROM "member_meal_selections" s WHERE s."menu_option_id" = o."id"
  );

UPDATE "meals" SET "active" = false WHERE "code" LIKE 'DEMO\_%';
UPDATE "addons" SET "active" = false WHERE "code" LIKE 'DEMO\_%';
UPDATE "promo_codes" SET "status" = 'RETIRED' WHERE "code" = 'DEMO10';

UPDATE "users" SET "password_hash" = NULL
WHERE "phone" IN ('+77000000201', '+77000000202', '+77000000203');

UPDATE "club_tiers" SET "name_kk" = 'Қатысушы', "name_ru" = 'Участник', "name_en" = 'Member'
WHERE "code" = 'DEMO_MEMBER' AND "name_ru" = 'MEMBER';
UPDATE "club_tiers" SET "name_kk" = 'Күміс', "name_ru" = 'Серебро', "name_en" = 'Silver'
WHERE "code" = 'DEMO_SILVER' AND "name_ru" = 'SILVER';
UPDATE "club_tiers" SET "name_kk" = 'Алтын', "name_ru" = 'Золото', "name_en" = 'Gold'
WHERE "code" = 'DEMO_GOLD' AND "name_ru" = 'GOLD';
UPDATE "club_tiers" SET "name_kk" = 'Платина', "name_ru" = 'Платина', "name_en" = 'Platinum'
WHERE "code" = 'DEMO_PLATINUM' AND "name_ru" = 'PLATINUM';

UPDATE "nutrition_rule_sets" SET
  "disclaimer_kk" = 'Медициналық норма емес',
  "disclaimer_ru" = 'Не является медицинской нормой',
  "disclaimer_en" = 'Not a medical standard'
WHERE "disclaimer_ru" LIKE 'DEMO:%';
