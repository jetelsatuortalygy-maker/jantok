-- Preserve paid extras while their delivery date is paused or moved.
-- Existing states remain valid; no order or payment data is rewritten.
ALTER TABLE "standalone_addon_orders"
  DROP CONSTRAINT "standalone_addon_orders_status_check";
ALTER TABLE "standalone_addon_orders"
  ADD CONSTRAINT "standalone_addon_orders_status_check"
  CHECK ("status" IN ('PLANNED', 'AWAITING_DECISION', 'CANCELLED', 'FULFILLED', 'DELIVERED', 'REFUNDED'));
