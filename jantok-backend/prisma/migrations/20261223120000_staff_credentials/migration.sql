CREATE TABLE "staff_credentials" (
    "employee_id" UUID NOT NULL,
    "password_hash" VARCHAR(255) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "staff_credentials_pkey" PRIMARY KEY ("employee_id")
);

ALTER TABLE "staff_credentials" ADD CONSTRAINT "staff_credentials_employee_id_fkey" FOREIGN KEY ("employee_id") REFERENCES "employees"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- PASSWORD_OTP stays allowed for sessions created before this change.
ALTER TABLE "user_sessions" DROP CONSTRAINT "user_sessions_auth_method_check";
ALTER TABLE "user_sessions"
  ADD CONSTRAINT "user_sessions_auth_method_check"
  CHECK ("auth_method" IN ('PASSWORD', 'OTP', 'PASSWORD_OTP', 'STAFF_PASSWORD'));
