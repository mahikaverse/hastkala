-- ============================================
-- Circular Exchange: Geo-segregation, Multi-photo, & Performance Indexes
-- ============================================

ALTER TABLE public.circular_exchange_materials
  ADD COLUMN IF NOT EXISTS latitude DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS longitude DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS pincode TEXT,
  ADD COLUMN IF NOT EXISTS locality TEXT,
  ADD COLUMN IF NOT EXISTS sub_locality TEXT,
  ADD COLUMN IF NOT EXISTS city TEXT,
  ADD COLUMN IF NOT EXISTS state TEXT,
  ADD COLUMN IF NOT EXISTS image_urls TEXT[] NOT NULL DEFAULT '{}';

ALTER TABLE public.circular_exchange_materials
  DROP CONSTRAINT IF EXISTS circular_exchange_materials_condition_check;

ALTER TABLE public.circular_exchange_materials
  ADD CONSTRAINT circular_exchange_materials_condition_check
  CHECK (condition IN ('Clean', 'Slightly Dirty', 'Mixed', 'Damaged'));

CREATE INDEX IF NOT EXISTS idx_ce_materials_active_geo
  ON public.circular_exchange_materials(status, available_quantity, latitude, longitude)
  WHERE status IN ('available', 'partially_available') AND available_quantity > 0;

CREATE INDEX IF NOT EXISTS idx_ce_materials_pincode
  ON public.circular_exchange_materials(pincode, locality)
  WHERE status IN ('available', 'partially_available') AND available_quantity > 0;
