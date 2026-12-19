-- Feature 09 & 10: Bulk Buyer Marketplace & Multi-Seller Bulk Cart
-- Extends HastKala Circular Exchange without duplicating materials or exchanges.

CREATE TABLE IF NOT EXISTS public.circular_exchange_saved_groups (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  buyer_id UUID NOT NULL,
  group_key TEXT NOT NULL,
  locality TEXT NOT NULL,
  pincode TEXT,
  material_category TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (buyer_id, group_key)
);

CREATE INDEX IF NOT EXISTS idx_ce_saved_groups_buyer
  ON public.circular_exchange_saved_groups (buyer_id);

CREATE TABLE IF NOT EXISTS public.circular_exchange_bulk_cart_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  buyer_id UUID NOT NULL,
  material_id UUID NOT NULL REFERENCES public.circular_exchange_materials(id) ON DELETE CASCADE,
  seller_id UUID NOT NULL,
  requested_quantity NUMERIC(12, 3) NOT NULL CHECK (requested_quantity > 0),
  unit TEXT NOT NULL,
  area_key TEXT NOT NULL,
  locality TEXT NOT NULL,
  pincode TEXT,
  material_category TEXT NOT NULL,
  condition TEXT NOT NULL,
  colour_type TEXT,
  colours TEXT[] NOT NULL DEFAULT '{}'::TEXT[],
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (buyer_id, material_id)
);

CREATE INDEX IF NOT EXISTS idx_ce_bulk_cart_buyer
  ON public.circular_exchange_bulk_cart_items (buyer_id);

CREATE TABLE IF NOT EXISTS public.circular_exchange_bulk_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reference_code TEXT NOT NULL UNIQUE,
  buyer_id UUID NOT NULL,
  material_category TEXT NOT NULL,
  required_quantity NUMERIC(12, 3) NOT NULL CHECK (required_quantity > 0),
  unit TEXT NOT NULL,
  area_key TEXT,
  locality TEXT,
  pincode TEXT,
  status TEXT NOT NULL DEFAULT 'open',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ce_bulk_requests_buyer
  ON public.circular_exchange_bulk_requests (buyer_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.circular_exchange_bulk_request_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  parent_request_id UUID NOT NULL REFERENCES public.circular_exchange_bulk_requests(id) ON DELETE CASCADE,
  seller_id UUID NOT NULL,
  material_id UUID NOT NULL REFERENCES public.circular_exchange_materials(id) ON DELETE CASCADE,
  request_id UUID REFERENCES public.circular_exchange_requests(id) ON DELETE SET NULL,
  exchange_id UUID REFERENCES public.circular_exchange_exchanges(id) ON DELETE SET NULL,
  requested_quantity NUMERIC(12, 3) NOT NULL CHECK (requested_quantity > 0),
  accepted_quantity NUMERIC(12, 3) DEFAULT 0,
  unit TEXT NOT NULL,
  proposed_price NUMERIC(12, 2),
  counter_price NUMERIC(12, 2),
  negotiation_status TEXT NOT NULL DEFAULT 'pending',
  buyer_note TEXT,
  seller_note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ce_bulk_items_parent
  ON public.circular_exchange_bulk_request_items (parent_request_id);

CREATE INDEX IF NOT EXISTS idx_ce_bulk_items_seller
  ON public.circular_exchange_bulk_request_items (seller_id);

CREATE TABLE IF NOT EXISTS public.circular_exchange_negotiations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  buyer_id UUID NOT NULL,
  seller_id UUID NOT NULL,
  material_id UUID NOT NULL REFERENCES public.circular_exchange_materials(id) ON DELETE CASCADE,
  bulk_request_item_id UUID REFERENCES public.circular_exchange_bulk_request_items(id) ON DELETE SET NULL,
  request_id UUID REFERENCES public.circular_exchange_requests(id) ON DELETE SET NULL,
  requested_quantity NUMERIC(12, 3) NOT NULL CHECK (requested_quantity > 0),
  proposed_price NUMERIC(12, 2),
  counter_quantity NUMERIC(12, 3),
  counter_price NUMERIC(12, 2),
  status TEXT NOT NULL DEFAULT 'open',
  messages JSONB NOT NULL DEFAULT '[]'::JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ce_negotiations_buyer
  ON public.circular_exchange_negotiations (buyer_id, updated_at DESC);

CREATE INDEX IF NOT EXISTS idx_ce_negotiations_seller
  ON public.circular_exchange_negotiations (seller_id, updated_at DESC);
