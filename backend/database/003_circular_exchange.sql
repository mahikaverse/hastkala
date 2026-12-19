-- ============================================
-- Feature 01: HastKala Circular Exchange
-- Material Reporting & Artisan Inventory
-- ============================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE TABLE IF NOT EXISTS public.circular_exchange_materials (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  artisan_id TEXT NOT NULL,
  material_category TEXT NOT NULL CHECK (
    material_category IN (
      'Cotton Fabric',
      'Silk Fabric',
      'Denim',
      'Wool',
      'Synthetic Fabric',
      'Yarn / Thread',
      'Mixed Textile',
      'Other'
    )
  ),
  quantity NUMERIC(12, 3) NOT NULL CHECK (quantity > 0),
  unit TEXT NOT NULL CHECK (unit IN ('kg', 'grams', 'metres', 'pieces')),
  condition TEXT NOT NULL CHECK (condition IN ('Clean', 'Mixed', 'Damaged')),
  location TEXT NOT NULL,
  description TEXT DEFAULT '',
  image_url TEXT,
  available_quantity NUMERIC(12, 3) NOT NULL CHECK (available_quantity >= 0),
  status TEXT NOT NULL DEFAULT 'available' CHECK (
    status IN ('available', 'reserved', 'claimed', 'archived')
  ),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_ce_materials_artisan_id
  ON public.circular_exchange_materials(artisan_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_ce_materials_status
  ON public.circular_exchange_materials(status);

-- Automatically maintain updated_at
CREATE OR REPLACE FUNCTION public.set_ce_materials_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_ce_materials_updated_at ON public.circular_exchange_materials;
CREATE TRIGGER trg_ce_materials_updated_at
  BEFORE UPDATE ON public.circular_exchange_materials
  FOR EACH ROW
  EXECUTE FUNCTION public.set_ce_materials_updated_at();

-- Row Level Security: artisans can only access their own records when using Supabase client directly
ALTER TABLE public.circular_exchange_materials ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Artisans can view own materials" ON public.circular_exchange_materials;
CREATE POLICY "Artisans can view own materials"
  ON public.circular_exchange_materials
  FOR SELECT
  USING (auth.uid()::text = artisan_id);

DROP POLICY IF EXISTS "Artisans can insert own materials" ON public.circular_exchange_materials;
CREATE POLICY "Artisans can insert own materials"
  ON public.circular_exchange_materials
  FOR INSERT
  WITH CHECK (auth.uid()::text = artisan_id);

DROP POLICY IF EXISTS "Artisans can update own materials" ON public.circular_exchange_materials;
CREATE POLICY "Artisans can update own materials"
  ON public.circular_exchange_materials
  FOR UPDATE
  USING (auth.uid()::text = artisan_id)
  WITH CHECK (auth.uid()::text = artisan_id);
