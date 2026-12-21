-- Customers see the courier link, phone and arrival time. Without a real
-- courier the snapshots stay NULL and the app shows nothing.
UPDATE "delivery_settings"
SET "tracking_link_enabled" = true,
    "courier_phone_enabled" = true,
    "eta_enabled" = true;
