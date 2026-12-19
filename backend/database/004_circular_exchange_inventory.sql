-- ============================================
-- Feature 02: My Material Inventory
-- Extend status values & DELETE RLS policy on circular_exchange_materials
-- ============================================

ALTER TABLE public.circular_exchange_materials
  DROP CONSTRAINT IF EXISTS circular_exchange_materials_status_check;

ALTER TABLE public.circular_exchange_materials
  ADD CONSTRAINT circular_exchange_materials_status_check
  CHECK (
    status IN (
      'available',
      'partially_available',
      'fully_used',
      'unavailable',
      'reserved',
      'claimed',
      'archived'
    )
  );

DROP POLICY IF EXISTS "Artisans can delete own materials" ON public.circular_exchange_materials;
CREATE POLICY "Artisans can delete own materials"
  ON public.circular_exchange_materials
  FOR DELETE
  USING (auth.uid()::text = artisan_id);
