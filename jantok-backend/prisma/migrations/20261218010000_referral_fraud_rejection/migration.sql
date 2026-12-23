-- Referrals that look like self-referrals are rejected instead of rewarded.
ALTER TYPE "referral_status" ADD VALUE IF NOT EXISTS 'REJECTED';

ALTER TABLE "referrals"
  ADD COLUMN "rejection_reason" VARCHAR(64),
  ADD COLUMN "rejected_at" TIMESTAMPTZ(3);
