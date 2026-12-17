CREATE TYPE "co_adult_status" AS ENUM ('INVITED', 'ACTIVE', 'REVOKED');

CREATE TABLE "household_co_adults" (
  "id" UUID NOT NULL DEFAULT gen_random_uuid(),
  "household_id" UUID NOT NULL,
  "phone" VARCHAR(20) NOT NULL,
  "user_id" UUID,
  "invited_by_user_id" UUID NOT NULL,
  "status" "co_adult_status" NOT NULL DEFAULT 'INVITED',
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "accepted_at" TIMESTAMPTZ(3),
  "revoked_at" TIMESTAMPTZ(3),
  CONSTRAINT "household_co_adults_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "household_co_adults_phone_e164_check" CHECK ("phone" ~ '^\+[1-9][0-9]{7,14}$'),
  CONSTRAINT "household_co_adults_active_user_check" CHECK ("status" <> 'ACTIVE' OR "user_id" IS NOT NULL)
);

CREATE INDEX "household_co_adults_household_id_status_idx" ON "household_co_adults"("household_id", "status");
CREATE INDEX "household_co_adults_phone_status_idx" ON "household_co_adults"("phone", "status");
CREATE INDEX "household_co_adults_user_id_status_idx" ON "household_co_adults"("user_id", "status");
-- One open invitation/access per phone per family, and one shared family per user.
CREATE UNIQUE INDEX "household_co_adults_open_phone_key" ON "household_co_adults"("household_id", "phone") WHERE "status" <> 'REVOKED';
CREATE UNIQUE INDEX "household_co_adults_active_user_key" ON "household_co_adults"("user_id") WHERE "status" = 'ACTIVE';

ALTER TABLE "household_co_adults" ADD CONSTRAINT "household_co_adults_household_id_fkey" FOREIGN KEY ("household_id") REFERENCES "households"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "household_co_adults" ADD CONSTRAINT "household_co_adults_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "household_co_adults" ADD CONSTRAINT "household_co_adults_invited_by_user_id_fkey" FOREIGN KEY ("invited_by_user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
