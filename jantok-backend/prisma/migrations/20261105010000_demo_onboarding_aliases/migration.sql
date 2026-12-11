CREATE TABLE "household_onboarding_drafts" (
  "household_id" UUID NOT NULL,
  "version" INTEGER NOT NULL DEFAULT 0,
  "step" VARCHAR(64) NOT NULL,
  "current_member_id" UUID,
  "encrypted_payload" TEXT NOT NULL,
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMPTZ(3) NOT NULL,
  CONSTRAINT "household_onboarding_drafts_pkey" PRIMARY KEY ("household_id"),
  CONSTRAINT "household_onboarding_drafts_household_id_fkey" FOREIGN KEY ("household_id") REFERENCES "households"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE TABLE "catalog_aliases" (
  "id" UUID NOT NULL DEFAULT gen_random_uuid(),
  "kind" VARCHAR(32) NOT NULL,
  "target_code" VARCHAR(100) NOT NULL,
  "locale" VARCHAR(8) NOT NULL,
  "value" VARCHAR(200) NOT NULL,
  "normalized" VARCHAR(200) NOT NULL,
  "verified" BOOLEAN NOT NULL DEFAULT false,
  "source" VARCHAR(100) NOT NULL,
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "catalog_aliases_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "catalog_aliases_kind_target_code_locale_normalized_key" ON "catalog_aliases"("kind", "target_code", "locale", "normalized");
CREATE INDEX "catalog_aliases_normalized_verified_idx" ON "catalog_aliases"("normalized", "verified");
ALTER TABLE "subscription_pauses" ADD COLUMN "cancelled_at" TIMESTAMPTZ(3), ADD COLUMN "original_end_date" DATE;
ALTER TABLE "loyalty_settings" ADD COLUMN "cashback_bonus_bps" INTEGER NOT NULL DEFAULT 0;
