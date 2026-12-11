ALTER TABLE "user_sessions"
  ADD COLUMN "auth_method" VARCHAR(24) NOT NULL DEFAULT 'PASSWORD';

ALTER TABLE "user_sessions"
  ADD CONSTRAINT "user_sessions_auth_method_check"
  CHECK ("auth_method" IN ('PASSWORD', 'OTP', 'PASSWORD_OTP'));
