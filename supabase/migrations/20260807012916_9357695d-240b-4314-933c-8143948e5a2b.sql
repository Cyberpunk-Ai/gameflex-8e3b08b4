
-- Catalogue
INSERT INTO public.achievements (name, description, icon, points, category, requirement_type, requirement_value) VALUES
('Profile Pro','Complete your profile with avatar, bio and game handle','user-check',150,'profile','profile_complete',1),
('First Blood','Win your first match','swords',100,'competition','wins',1),
('Rising Star','Win 5 matches','flame',250,'competition','wins',5),
('Veteran','Win 25 matches','shield',600,'competition','wins',25),
('Legend','Win 100 matches','crown',2000,'competition','wins',100),
('Contender','Play your first tournament','trophy',100,'participation','tournaments_played',1),
('Regular','Play 5 tournaments','calendar',300,'participation','tournaments_played',5),
('Grinder','Play 25 tournaments','activity',800,'participation','tournaments_played',25),
('Point Hunter','Earn 500 ranking points','target',300,'competition','points',500),
('Point Master','Earn 2500 ranking points','zap',900,'competition','points',2500),
('First Payday','Earn your first winnings','wallet',200,'earnings','earnings',1),
('Big Earner','Earn KES 10,000 in winnings','banknote',1000,'earnings','earnings',10000),
('Recruiter','Refer 3 players','user-plus',300,'social','referrals',3),
('Ambassador','Refer 10 players','megaphone',900,'social','referrals',10),
('Getting Known','Reach 10 followers','users',200,'social','followers',10),
('Influencer','Reach 100 followers','star',800,'social','followers',100),
('Squad Up','Join a squad','users-round',100,'social','squads',1),
('First Post','Share your first status','message-square',75,'social','posts',1),
('Storyteller','Share 20 statuses','book-open',400,'social','posts',20)
ON CONFLICT DO NOTHING;

-- Metric evaluation
CREATE OR REPLACE FUNCTION public.evaluate_achievements(_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  m jsonb;
  rec record;
BEGIN
  IF _user_id IS NULL THEN RETURN; END IF;

  SELECT jsonb_build_object(
    'profile_complete', CASE WHEN p.username IS NOT NULL AND coalesce(p.avatar_url,'') <> ''
                              AND coalesce(p.bio,'') <> '' AND coalesce(p.game_handle,'') <> ''
                         THEN 1 ELSE 0 END,
    'followers', coalesce(p.followers_count, 0),
    'wins', coalesce(s.wins, 0),
    'tournaments_played', coalesce(s.tournaments_played, 0),
    'points', coalesce(s.points, 0),
    'earnings', coalesce(s.earnings, 0),
    'referrals', (SELECT count(*) FROM public.referrals r WHERE r.referrer_id = _user_id),
    'squads', (SELECT count(*) FROM public.squad_members sm WHERE sm.user_id = _user_id),
    'posts', (SELECT count(*) FROM public.user_statuses us WHERE us.user_id = _user_id)
  )
  INTO m
  FROM public.profiles p
  LEFT JOIN public.leaderboard_stats s ON s.user_id = p.user_id
  WHERE p.user_id = _user_id;

  IF m IS NULL THEN RETURN; END IF;

  FOR rec IN
    SELECT a.id, a.name, a.points
    FROM public.achievements a
    WHERE (m ->> a.requirement_type) IS NOT NULL
      AND (m ->> a.requirement_type)::numeric >= a.requirement_value
      AND NOT EXISTS (
        SELECT 1 FROM public.user_achievements ua
        WHERE ua.user_id = _user_id AND ua.achievement_id = a.id
      )
  LOOP
    INSERT INTO public.user_achievements (user_id, achievement_id)
    VALUES (_user_id, rec.id)
    ON CONFLICT (user_id, achievement_id) DO NOTHING;

    INSERT INTO public.notifications (user_id, type, title, message, action_url)
    VALUES (_user_id, 'system', 'Achievement unlocked',
            rec.name || ' — +' || rec.points || ' points', '/achievements');
  END LOOP;
END; $$;

REVOKE ALL ON FUNCTION public.evaluate_achievements(uuid) FROM PUBLIC, anon, authenticated;

-- Trigger wrappers
CREATE OR REPLACE FUNCTION public.trg_evaluate_achievements_self()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM public.evaluate_achievements(COALESCE(NEW.user_id, OLD.user_id));
  RETURN NULL;
END; $$;
REVOKE ALL ON FUNCTION public.trg_evaluate_achievements_self() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.trg_evaluate_achievements_referrer()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM public.evaluate_achievements(COALESCE(NEW.referrer_id, OLD.referrer_id));
  RETURN NULL;
END; $$;
REVOKE ALL ON FUNCTION public.trg_evaluate_achievements_referrer() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.trg_evaluate_achievements_following()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM public.evaluate_achievements(COALESCE(NEW.following_id, OLD.following_id));
  RETURN NULL;
END; $$;
REVOKE ALL ON FUNCTION public.trg_evaluate_achievements_following() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS achievements_on_profile ON public.profiles;
CREATE TRIGGER achievements_on_profile AFTER INSERT OR UPDATE ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.trg_evaluate_achievements_self();

DROP TRIGGER IF EXISTS achievements_on_stats ON public.leaderboard_stats;
CREATE TRIGGER achievements_on_stats AFTER INSERT OR UPDATE ON public.leaderboard_stats
FOR EACH ROW EXECUTE FUNCTION public.trg_evaluate_achievements_self();

DROP TRIGGER IF EXISTS achievements_on_squad_member ON public.squad_members;
CREATE TRIGGER achievements_on_squad_member AFTER INSERT ON public.squad_members
FOR EACH ROW EXECUTE FUNCTION public.trg_evaluate_achievements_self();

DROP TRIGGER IF EXISTS achievements_on_status ON public.user_statuses;
CREATE TRIGGER achievements_on_status AFTER INSERT ON public.user_statuses
FOR EACH ROW EXECUTE FUNCTION public.trg_evaluate_achievements_self();

DROP TRIGGER IF EXISTS achievements_on_referral ON public.referrals;
CREATE TRIGGER achievements_on_referral AFTER INSERT OR UPDATE ON public.referrals
FOR EACH ROW EXECUTE FUNCTION public.trg_evaluate_achievements_referrer();

DROP TRIGGER IF EXISTS achievements_on_follow ON public.user_follows;
CREATE TRIGGER achievements_on_follow AFTER INSERT ON public.user_follows
FOR EACH ROW EXECUTE FUNCTION public.trg_evaluate_achievements_following();

-- Backfill
DO $$
DECLARE u uuid;
BEGIN
  FOR u IN SELECT user_id FROM public.profiles LOOP
    PERFORM public.evaluate_achievements(u);
  END LOOP;
END $$;
