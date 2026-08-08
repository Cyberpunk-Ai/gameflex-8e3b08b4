ALTER TABLE public.squads ADD COLUMN IF NOT EXISTS color text NOT NULL DEFAULT '142 76% 45%';

CREATE OR REPLACE FUNCTION public.sync_tournament_participants()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  tid uuid;
BEGIN
  tid := COALESCE(NEW.tournament_id, OLD.tournament_id);
  UPDATE public.tournaments t
     SET current_participants = (
       SELECT count(*) FROM public.registrations r
        WHERE r.tournament_id = tid
          AND r.status IN ('pending','confirmed','checked_in')
     )
   WHERE t.id = tid;
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_tournament_participants ON public.registrations;
CREATE TRIGGER trg_sync_tournament_participants
AFTER INSERT OR UPDATE OR DELETE ON public.registrations
FOR EACH ROW EXECUTE FUNCTION public.sync_tournament_participants();

UPDATE public.tournaments t
   SET current_participants = (
     SELECT count(*) FROM public.registrations r
      WHERE r.tournament_id = t.id
        AND r.status IN ('pending','confirmed','checked_in')
   );

ALTER TABLE public.tournaments REPLICA IDENTITY FULL;
ALTER TABLE public.registrations REPLICA IDENTITY FULL;

DO $$
BEGIN
  BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.tournaments;
  EXCEPTION WHEN duplicate_object THEN NULL;
  END;
  BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.registrations;
  EXCEPTION WHEN duplicate_object THEN NULL;
  END;
END $$;