-- Schema: per-person invitation rows, side, created_at, normalized groups.
-- Idempotent and safe to run against the live wedding database.

BEGIN;

-- ---------------------------------------------------------------------------
-- guests: add side + created_at
-- ---------------------------------------------------------------------------
ALTER TABLE public.guests
  ADD COLUMN IF NOT EXISTS side TEXT;

ALTER TABLE public.guests
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ;

UPDATE public.guests
SET created_at = COALESCE(created_at, updated_at, NOW())
WHERE created_at IS NULL;

ALTER TABLE public.guests
  ALTER COLUMN created_at SET DEFAULT NOW();

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'guests_side_check'
      AND conrelid = 'public.guests'::regclass
  ) THEN
    ALTER TABLE public.guests
      ADD CONSTRAINT guests_side_check
      CHECK (side IS NULL OR side IN ('sara', 'mauricio', 'ambos'));
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS guests_side_idx ON public.guests (side);
CREATE INDEX IF NOT EXISTS guests_group_name_idx ON public.guests (group_name);

-- Normalize leftover free-text group labels even before the audited backfill.
UPDATE public.guests SET group_name = 'Sara''s Friends'
WHERE group_name IN ('Sara''s Friend', 'Sara''s Friends');

UPDATE public.guests SET group_name = 'Amigos MBA'
WHERE group_name IN ('Amigo MBA', 'Amigos MBA', 'MBA');

UPDATE public.guests SET group_name = 'Amigos Mau'
WHERE group_name IN ('Amigo Mau', 'Amigos Mau');

UPDATE public.guests SET group_name = 'Amigos de ambos'
WHERE group_name IN ('Both', 'Amigos de ambos');

UPDATE public.guests SET group_name = NULL
WHERE group_name IN ('Unknown', '');

-- ---------------------------------------------------------------------------
-- invitation_people: one row per person on an invitation
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.invitation_people (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  guest_id    UUID NOT NULL REFERENCES public.guests(id) ON DELETE CASCADE,
  full_name   TEXT NOT NULL,
  is_primary  BOOLEAN NOT NULL DEFAULT FALSE,
  attending   BOOLEAN,
  is_child    BOOLEAN NOT NULL DEFAULT FALSE,
  sort_order  INTEGER NOT NULL DEFAULT 0,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS invitation_people_guest_id_idx
  ON public.invitation_people (guest_id);

CREATE INDEX IF NOT EXISTS invitation_people_guest_sort_idx
  ON public.invitation_people (guest_id, sort_order);

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'invitation_people_full_name_check'
      AND conrelid = 'public.invitation_people'::regclass
  ) THEN
    ALTER TABLE public.invitation_people
      ADD CONSTRAINT invitation_people_full_name_check
      CHECK (char_length(btrim(full_name)) > 0);
  END IF;
END $$;

-- Keep guests.is_attending in sync with per-person answers:
-- true  = at least one person is attending
-- false = every person declined
-- null  = unanswered (no people, or at least one person still pending and nobody confirmed)
CREATE OR REPLACE FUNCTION public.sync_guest_attendance_from_people()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  target_guest UUID;
  any_yes BOOLEAN;
  any_pending BOOLEAN;
  people_count INTEGER;
BEGIN
  target_guest := COALESCE(NEW.guest_id, OLD.guest_id);

  SELECT
    COUNT(*)::INTEGER,
    COALESCE(BOOL_OR(attending IS TRUE), FALSE),
    COALESCE(BOOL_OR(attending IS NULL), FALSE)
  INTO people_count, any_yes, any_pending
  FROM public.invitation_people
  WHERE guest_id = target_guest;

  UPDATE public.guests
  SET
    is_attending = CASE
      WHEN people_count = 0 THEN is_attending
      WHEN any_yes THEN TRUE
      WHEN any_pending THEN NULL
      ELSE FALSE
    END,
    updated_at = NOW()
  WHERE id = target_guest;

  RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS invitation_people_sync_attendance ON public.invitation_people;
CREATE TRIGGER invitation_people_sync_attendance
AFTER INSERT OR UPDATE OR DELETE ON public.invitation_people
FOR EACH ROW
EXECUTE PROCEDURE public.sync_guest_attendance_from_people();

CREATE OR REPLACE FUNCTION public.touch_invitation_people_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.updated_at := NOW();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS invitation_people_touch_updated_at ON public.invitation_people;
CREATE TRIGGER invitation_people_touch_updated_at
BEFORE UPDATE ON public.invitation_people
FOR EACH ROW
EXECUTE PROCEDURE public.touch_invitation_people_updated_at();

ALTER TABLE public.invitation_people ENABLE ROW LEVEL SECURITY;

COMMIT;
