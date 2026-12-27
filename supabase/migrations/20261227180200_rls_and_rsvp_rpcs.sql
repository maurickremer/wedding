-- Lock down guests + invitation_people and expose token-scoped RSVP RPCs.
-- Idempotent. Apply AFTER the schema and backfill migrations.

BEGIN;

-- ---------------------------------------------------------------------------
-- Drop every existing policy on the two tables, then recreate a closed model.
-- ---------------------------------------------------------------------------
DO $$
DECLARE
  pol RECORD;
BEGIN
  FOR pol IN
    SELECT policyname, tablename
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename IN ('guests', 'invitation_people')
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', pol.policyname, pol.tablename);
  END LOOP;
END $$;

ALTER TABLE public.guests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invitation_people ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.guests FROM PUBLIC, anon;
REVOKE ALL ON TABLE public.invitation_people FROM PUBLIC, anon;

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.guests TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.invitation_people TO authenticated;

-- Admin access: signed-in Supabase Auth users only.
-- Disable public sign-ups in Authentication → Providers → Email so only
-- accounts you create can reach these policies.
CREATE POLICY guests_admin_select
  ON public.guests
  FOR SELECT
  TO authenticated
  USING ((SELECT auth.uid()) IS NOT NULL);

CREATE POLICY guests_admin_insert
  ON public.guests
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT auth.uid()) IS NOT NULL);

CREATE POLICY guests_admin_update
  ON public.guests
  FOR UPDATE
  TO authenticated
  USING ((SELECT auth.uid()) IS NOT NULL)
  WITH CHECK ((SELECT auth.uid()) IS NOT NULL);

CREATE POLICY guests_admin_delete
  ON public.guests
  FOR DELETE
  TO authenticated
  USING ((SELECT auth.uid()) IS NOT NULL);

CREATE POLICY invitation_people_admin_select
  ON public.invitation_people
  FOR SELECT
  TO authenticated
  USING ((SELECT auth.uid()) IS NOT NULL);

CREATE POLICY invitation_people_admin_insert
  ON public.invitation_people
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT auth.uid()) IS NOT NULL);

CREATE POLICY invitation_people_admin_update
  ON public.invitation_people
  FOR UPDATE
  TO authenticated
  USING ((SELECT auth.uid()) IS NOT NULL)
  WITH CHECK ((SELECT auth.uid()) IS NOT NULL);

CREATE POLICY invitation_people_admin_delete
  ON public.invitation_people
  FOR DELETE
  TO authenticated
  USING ((SELECT auth.uid()) IS NOT NULL);

-- ---------------------------------------------------------------------------
-- Token-scoped RSVP helpers. SECURITY DEFINER is required so anon can read
-- and update a single invitation without table-wide SELECT/UPDATE.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rsvp_ping()
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT TRUE;
$$;

CREATE OR REPLACE FUNCTION public.get_invitation_by_token(p_token UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  inv public.guests%ROWTYPE;
  people JSONB;
BEGIN
  IF p_token IS NULL THEN
    RETURN NULL;
  END IF;

  SELECT * INTO inv
  FROM public.guests
  WHERE token = p_token
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', p.id,
    'full_name', p.full_name,
    'is_primary', p.is_primary,
    'attending', p.attending,
    'is_child', p.is_child,
    'sort_order', p.sort_order
  ) ORDER BY p.sort_order, p.created_at), '[]'::JSONB)
  INTO people
  FROM public.invitation_people p
  WHERE p.guest_id = inv.id;

  -- Fallback for invitations that have not been backfilled yet.
  IF people = '[]'::JSONB THEN
    people := jsonb_build_array(jsonb_build_object(
      'id', NULL,
      'full_name', inv.name,
      'is_primary', TRUE,
      'attending', inv.is_attending,
      'is_child', FALSE,
      'sort_order', 0
    ));
  END IF;

  RETURN jsonb_build_object(
    'id', inv.id,
    'name', inv.name,
    'email', inv.email,
    'phone', inv.phone,
    'notes', inv.notes,
    'arrival_day', inv.arrival_day,
    'is_attending', inv.is_attending,
    'event_selections', inv.event_selections,
    'people', people
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.submit_rsvp(
  p_token UUID,
  p_people JSONB,
  p_email TEXT DEFAULT NULL,
  p_phone TEXT DEFAULT NULL,
  p_notes TEXT DEFAULT NULL,
  p_arrival_day DATE DEFAULT NULL,
  p_event_selections JSONB DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  inv public.guests%ROWTYPE;
  person JSONB;
  person_id UUID;
  person_name TEXT;
  person_attending BOOLEAN;
  person_child BOOLEAN;
  next_sort INTEGER;
  companion_names JSONB := '[]'::JSONB;
  any_yes BOOLEAN := FALSE;
  any_pending BOOLEAN := FALSE;
  people_count INTEGER := 0;
BEGIN
  IF p_token IS NULL THEN
    RAISE EXCEPTION 'missing token';
  END IF;

  SELECT * INTO inv
  FROM public.guests
  WHERE token = p_token
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'invitation not found';
  END IF;

  IF p_people IS NULL OR jsonb_typeof(p_people) <> 'array' OR jsonb_array_length(p_people) = 0 THEN
    RAISE EXCEPTION 'people payload required';
  END IF;

  SELECT COALESCE(MAX(sort_order), -1) + 1
  INTO next_sort
  FROM public.invitation_people
  WHERE guest_id = inv.id;

  FOR person IN SELECT value FROM jsonb_array_elements(p_people)
  LOOP
    person_name := btrim(COALESCE(person->>'full_name', ''));
    IF person_name = '' THEN
      RAISE EXCEPTION 'person name required';
    END IF;
    IF char_length(person_name) > 120 THEN
      RAISE EXCEPTION 'person name too long';
    END IF;

    IF person ? 'attending' AND person->>'attending' IS NOT NULL THEN
      person_attending := (person->>'attending')::BOOLEAN;
    ELSE
      person_attending := NULL;
    END IF;

    person_child := COALESCE((person->>'is_child')::BOOLEAN, FALSE);

    IF person->>'id' IS NOT NULL AND person->>'id' <> '' THEN
      person_id := (person->>'id')::UUID;
      UPDATE public.invitation_people
      SET
        attending = person_attending,
        full_name = CASE WHEN is_primary THEN full_name ELSE person_name END,
        is_child = person_child,
        updated_at = NOW()
      WHERE id = person_id
        AND guest_id = inv.id;

      IF NOT FOUND THEN
        RAISE EXCEPTION 'person does not belong to this invitation';
      END IF;
    ELSE
      INSERT INTO public.invitation_people (
        guest_id, full_name, is_primary, attending, is_child, sort_order
      ) VALUES (
        inv.id, person_name, FALSE, person_attending, person_child, next_sort
      );
      next_sort := next_sort + 1;
    END IF;
  END LOOP;

  SELECT
    COUNT(*)::INTEGER,
    COALESCE(BOOL_OR(attending IS TRUE), FALSE),
    COALESCE(BOOL_OR(attending IS NULL), FALSE),
    COALESCE(jsonb_agg(to_jsonb(full_name) ORDER BY sort_order) FILTER (WHERE is_primary IS NOT TRUE AND attending IS TRUE), '[]'::JSONB)
  INTO people_count, any_yes, any_pending, companion_names
  FROM public.invitation_people
  WHERE guest_id = inv.id;

  UPDATE public.guests
  SET
    email = CASE WHEN p_email IS NULL THEN email ELSE NULLIF(btrim(p_email), '') END,
    phone = CASE WHEN p_phone IS NULL THEN phone ELSE NULLIF(btrim(p_phone), '') END,
    notes = CASE WHEN p_notes IS NULL THEN notes ELSE NULLIF(btrim(p_notes), '') END,
    arrival_day = CASE
      WHEN NOT any_yes THEN arrival_day
      WHEN p_arrival_day IS NULL THEN arrival_day
      ELSE p_arrival_day
    END,
    event_selections = CASE
      WHEN any_yes AND p_event_selections IS NOT NULL THEN p_event_selections
      ELSE event_selections
    END,
    plus_one_confirmed = jsonb_array_length(companion_names) > 0,
    plus_one_name = CASE
      WHEN jsonb_array_length(companion_names) > 0 THEN companion_names::TEXT
      ELSE plus_one_name
    END,
    is_attending = CASE
      WHEN people_count = 0 THEN is_attending
      WHEN any_yes THEN TRUE
      WHEN any_pending THEN NULL
      ELSE FALSE
    END,
    updated_at = NOW()
  WHERE id = inv.id;

  RETURN public.get_invitation_by_token(p_token);
END;
$$;

REVOKE ALL ON FUNCTION public.rsvp_ping() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_invitation_by_token(UUID) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.submit_rsvp(UUID, JSONB, TEXT, TEXT, TEXT, DATE, JSONB) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.rsvp_ping() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_invitation_by_token(UUID) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.submit_rsvp(UUID, JSONB, TEXT, TEXT, TEXT, DATE, JSONB) TO anon, authenticated;

COMMIT;
