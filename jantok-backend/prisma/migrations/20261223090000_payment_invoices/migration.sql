-- Robokassa identifies a payment by a positive 32-bit number that must never
-- repeat within one shop. Numbering starts from the seconds since the end of
-- 2023, so a reinstalled database does not reuse numbers of the previous one.
CREATE TABLE "payment_invoices" (
  "id" SERIAL NOT NULL,
  "idempotency_key" VARCHAR(160) NOT NULL,
  "amount_kzt" INTEGER NOT NULL,
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "payment_invoices_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "payment_invoices_amount_check" CHECK ("amount_kzt" > 0)
);
CREATE UNIQUE INDEX "payment_invoices_idempotency_key_key" ON "payment_invoices"("idempotency_key");
SELECT setval('payment_invoices_id_seq', (EXTRACT(EPOCH FROM now()) - 1704000000)::bigint);
