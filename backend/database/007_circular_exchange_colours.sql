-- Feature: Fabric Colour & Colour Pattern for HastKala Circular Exchange
-- Extends existing circular_exchange_materials table without creating duplicate tables.
-- Existing records without colour info remain valid (nullable columns / empty array default).

ALTER TABLE public.circular_exchange_materials
  ADD COLUMN IF NOT EXISTS colour_type TEXT,
  ADD COLUMN IF NOT EXISTS colours TEXT[] NOT NULL DEFAULT '{}'::TEXT[],
  ADD COLUMN IF NOT EXISTS dominant_colour TEXT,
  ADD COLUMN IF NOT EXISTS background_colour TEXT;

-- Index for colour filtering in Nearby Materials and Material Pools
CREATE INDEX IF NOT EXISTS idx_circular_materials_colour_type
  ON public.circular_exchange_materials (colour_type)
  WHERE colour_type IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_circular_materials_colours_gin
  ON public.circular_exchange_materials USING GIN (colours);
