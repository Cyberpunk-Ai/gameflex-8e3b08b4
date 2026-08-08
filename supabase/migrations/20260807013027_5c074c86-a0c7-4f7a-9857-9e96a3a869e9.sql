
CREATE OR REPLACE FUNCTION public.recompute_player_stats(_user_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _wins int; _losses int; _played int; _earnings numeric;
BEGIN
  IF _user_id IS NULL THEN RETURN; END IF;

  SELECT count(*) FILTER (WHERE m.winner_id = _user_id),
         count(*) FILTER (WHERE m.winner_id IS NOT NULL AND m.winner_id <> _user_id)
    INTO _wins, _losses
  FROM public.matches m
  WHERE m.status = 'completed' AND _user_id IN (m.player1_id, m.player2_id);

  SELECT count(DISTINCT r.tournament_id) INTO _played
  FROM public.registrations r
  WHERE r.user_id = _user_id AND r.status IN ('confirmed','checked_in');

  SELECT coalesce(sum(rw.amount), 0) INTO _earnings
  FROM public.rewards rw
  WHERE rw.user_id = _user_id AND rw.type = 'prize';

  INSERT INTO public.leaderboard_stats (user_id, wins, losses, tournaments_played, earnings, points)
  VALUES (_user_id, _wins, _losses, _played, _earnings, _wins * 10 + _played * 5)
  ON CONFLICT (user_id) DO UPDATE
    SET wins = EXCLUDED.wins,
        losses = EXCLUDED.losses,
        tournaments_played = EXCLUDED.tournaments_played,
        earnings = EXCLUDED.earnings,
        points = EXCLUDED.points,
        updated_at = now();
END; $$;
REVOKE ALL ON FUNCTION public.recompute_player_stats(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.trg_recompute_stats_match()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM public.recompute_player_stats(u) FROM (
    SELECT DISTINCT unnest(ARRAY[NEW.player1_id, NEW.player2_id, OLD.player1_id, OLD.player2_id]) AS u
  ) s WHERE u IS NOT NULL;
  RETURN NULL;
END; $$;
REVOKE ALL ON FUNCTION public.trg_recompute_stats_match() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.trg_recompute_stats_user()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM public.recompute_player_stats(COALESCE(NEW.user_id, OLD.user_id));
  RETURN NULL;
END; $$;
REVOKE ALL ON FUNCTION public.trg_recompute_stats_user() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS stats_on_match ON public.matches;
CREATE TRIGGER stats_on_match AFTER INSERT OR UPDATE ON public.matches
FOR EACH ROW EXECUTE FUNCTION public.trg_recompute_stats_match();

DROP TRIGGER IF EXISTS stats_on_registration ON public.registrations;
CREATE TRIGGER stats_on_registration AFTER INSERT OR UPDATE OR DELETE ON public.registrations
FOR EACH ROW EXECUTE FUNCTION public.trg_recompute_stats_user();

DROP TRIGGER IF EXISTS stats_on_reward ON public.rewards;
CREATE TRIGGER stats_on_reward AFTER INSERT OR UPDATE OR DELETE ON public.rewards
FOR EACH ROW EXECUTE FUNCTION public.trg_recompute_stats_user();

DO $$
DECLARE u uuid;
BEGIN
  FOR u IN SELECT user_id FROM public.profiles LOOP
    PERFORM public.recompute_player_stats(u);
  END LOOP;
END $$;
