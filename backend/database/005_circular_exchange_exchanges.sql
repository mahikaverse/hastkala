-- ============================================
-- Features 04 & 05: Nearby Material Exchange & Exchange Tracking
-- ============================================

ALTER TABLE public.circular_exchange_materials
  ADD COLUMN IF NOT EXISTS reserved_quantity NUMERIC(12, 3) NOT NULL DEFAULT 0
  CHECK (reserved_quantity >= 0);

-- 1. Exchange Requests Table
CREATE TABLE IF NOT EXISTS public.circular_exchange_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  material_id UUID NOT NULL REFERENCES public.circular_exchange_materials(id) ON DELETE CASCADE,
  provider_id TEXT NOT NULL,
  requester_id TEXT NOT NULL,
  requested_quantity NUMERIC(12, 3) NOT NULL CHECK (requested_quantity > 0),
  unit TEXT NOT NULL CHECK (unit IN ('kg', 'grams', 'metres', 'pieces')),
  message TEXT DEFAULT '',
  status TEXT NOT NULL DEFAULT 'pending' CHECK (
    status IN ('pending', 'accepted', 'rejected', 'cancelled', 'completed')
  ),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_ce_requests_provider
  ON public.circular_exchange_requests(provider_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ce_requests_requester
  ON public.circular_exchange_requests(requester_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ce_requests_material
  ON public.circular_exchange_requests(material_id, status);

-- 2. Material Exchanges Table
CREATE TABLE IF NOT EXISTS public.circular_exchange_exchanges (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id UUID NOT NULL UNIQUE REFERENCES public.circular_exchange_requests(id) ON DELETE CASCADE,
  material_id UUID NOT NULL REFERENCES public.circular_exchange_materials(id) ON DELETE CASCADE,
  provider_id TEXT NOT NULL,
  requester_id TEXT NOT NULL,
  material_category TEXT NOT NULL,
  agreed_quantity NUMERIC(12, 3) NOT NULL CHECK (agreed_quantity > 0),
  unit TEXT NOT NULL CHECK (unit IN ('kg', 'grams', 'metres', 'pieces')),
  general_location TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'request_accepted' CHECK (
    status IN (
      'request_accepted',
      'handover_planned',
      'material_handed_over',
      'awaiting_confirmation',
      'completed',
      'cancelled',
      'disputed'
    )
  ),
  provider_confirmed_handover BOOLEAN NOT NULL DEFAULT false,
  requester_confirmed_receipt BOOLEAN NOT NULL DEFAULT false,
  handover_note TEXT DEFAULT '',
  issue_description TEXT DEFAULT '',
  timeline JSONB NOT NULL DEFAULT '[]'::jsonb,
  inventory_deducted BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_ce_exchanges_provider
  ON public.circular_exchange_exchanges(provider_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ce_exchanges_requester
  ON public.circular_exchange_exchanges(requester_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ce_exchanges_status
  ON public.circular_exchange_exchanges(status, created_at DESC);

-- Triggers for updated_at
DROP TRIGGER IF EXISTS trg_ce_requests_updated_at ON public.circular_exchange_requests;
CREATE TRIGGER trg_ce_requests_updated_at
  BEFORE UPDATE ON public.circular_exchange_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.set_ce_materials_updated_at();

DROP TRIGGER IF EXISTS trg_ce_exchanges_updated_at ON public.circular_exchange_exchanges;
CREATE TRIGGER trg_ce_exchanges_updated_at
  BEFORE UPDATE ON public.circular_exchange_exchanges
  FOR EACH ROW
  EXECUTE FUNCTION public.set_ce_materials_updated_at();

-- Atomic RPC to accept a request, reserve quantity, and create the exchange row
CREATE OR REPLACE FUNCTION public.accept_circular_exchange_request(
  p_request_id UUID,
  p_provider_id TEXT
)
RETURNS JSONB AS $$
DECLARE
  v_req public.circular_exchange_requests%ROWTYPE;
  v_mat public.circular_exchange_materials%ROWTYPE;
  v_new_avail NUMERIC(12, 3);
  v_new_reserved NUMERIC(12, 3);
  v_new_mat_status TEXT;
  v_exchange_id UUID;
  v_now TIMESTAMPTZ := now();
  v_timeline JSONB;
BEGIN
  SELECT * INTO v_req
  FROM public.circular_exchange_requests
  WHERE id = p_request_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'REQUEST_NOT_FOUND';
  END IF;

  IF v_req.provider_id <> p_provider_id THEN
    RAISE EXCEPTION 'FORBIDDEN';
  END IF;

  IF v_req.status <> 'pending' THEN
    RAISE EXCEPTION 'REQUEST_NOT_PENDING';
  END IF;

  SELECT * INTO v_mat
  FROM public.circular_exchange_materials
  WHERE id = v_req.material_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'MATERIAL_NOT_FOUND';
  END IF;

  IF v_mat.status NOT IN ('available', 'partially_available') OR v_mat.available_quantity < v_req.requested_quantity THEN
    RAISE EXCEPTION 'INSUFFICIENT_QUANTITY';
  END IF;

  v_new_avail := v_mat.available_quantity - v_req.requested_quantity;
  v_new_reserved := v_mat.reserved_quantity + v_req.requested_quantity;

  IF v_new_avail = 0 THEN
    v_new_mat_status := 'reserved';
  ELSIF v_new_avail < v_mat.quantity THEN
    v_new_mat_status := 'partially_available';
  ELSE
    v_new_mat_status := 'available';
  END IF;

  UPDATE public.circular_exchange_materials
  SET available_quantity = v_new_avail,
      reserved_quantity = v_new_reserved,
      status = v_new_mat_status,
      updated_at = v_now
  WHERE id = v_mat.id;

  UPDATE public.circular_exchange_requests
  SET status = 'accepted',
      updated_at = v_now
  WHERE id = v_req.id;

  v_timeline := jsonb_build_array(
    jsonb_build_object(
      'status', 'request_accepted',
      'label', 'Request Accepted',
      'actor_role', 'provider',
      'note', 'Quantity reserved for handover coordination.',
      'timestamp', v_now
    )
  );

  INSERT INTO public.circular_exchange_exchanges (
    request_id,
    material_id,
    provider_id,
    requester_id,
    material_category,
    agreed_quantity,
    unit,
    general_location,
    status,
    timeline,
    created_at,
    updated_at
  ) VALUES (
    v_req.id,
    v_mat.id,
    v_req.provider_id,
    v_req.requester_id,
    v_mat.material_category,
    v_req.requested_quantity,
    v_req.unit,
    v_mat.location,
    'request_accepted',
    v_timeline,
    v_now,
    v_now
  )
  RETURNING id INTO v_exchange_id;

  RETURN jsonb_build_object(
    'request_id', v_req.id,
    'exchange_id', v_exchange_id
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Row Level Security
ALTER TABLE public.circular_exchange_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.circular_exchange_exchanges ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Participants can view own requests" ON public.circular_exchange_requests;
CREATE POLICY "Participants can view own requests"
  ON public.circular_exchange_requests
  FOR SELECT
  USING (auth.uid()::text = provider_id OR auth.uid()::text = requester_id);

DROP POLICY IF EXISTS "Requesters can create requests" ON public.circular_exchange_requests;
CREATE POLICY "Requesters can create requests"
  ON public.circular_exchange_requests
  FOR INSERT
  WITH CHECK (auth.uid()::text = requester_id);

DROP POLICY IF EXISTS "Participants can view own exchanges" ON public.circular_exchange_exchanges;
CREATE POLICY "Participants can view own exchanges"
  ON public.circular_exchange_exchanges
  FOR SELECT
  USING (auth.uid()::text = provider_id OR auth.uid()::text = requester_id);
