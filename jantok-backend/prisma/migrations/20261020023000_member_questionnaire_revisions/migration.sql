CREATE TABLE "member_questionnaire_revisions" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "member_id" UUID NOT NULL,
    "version" INTEGER NOT NULL,
    "encrypted_payload" TEXT NOT NULL,
    "key_version" INTEGER NOT NULL DEFAULT 1,
    "created_by_user_id" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "member_questionnaire_revisions_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "member_questionnaire_revisions_member_id_version_key" ON "member_questionnaire_revisions"("member_id", "version");
CREATE INDEX "member_questionnaire_revisions_member_id_created_at_idx" ON "member_questionnaire_revisions"("member_id", "created_at");
ALTER TABLE "member_questionnaire_revisions" ADD CONSTRAINT "member_questionnaire_revisions_member_id_fkey" FOREIGN KEY ("member_id") REFERENCES "household_members"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
