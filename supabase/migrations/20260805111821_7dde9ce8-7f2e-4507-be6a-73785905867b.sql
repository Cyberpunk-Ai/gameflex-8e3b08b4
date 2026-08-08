-- Rewards: owner may claim only
CREATE OR REPLACE FUNCTION public.protect_reward_columns()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.has_role(auth.uid(), 'admin') THEN
    NEW.user_id       := OLD.user_id;
    NEW.tournament_id := OLD.tournament_id;
    NEW.type          := OLD.type;
    NEW.amount        := OLD.amount;
    NEW.description   := OLD.description;
    NEW.expires_at    := OLD.expires_at;
    IF NEW.status IS DISTINCT FROM OLD.status AND NEW.status <> 'claimed' THEN
      RAISE EXCEPTION 'Only claiming is allowed';
    END IF;
  END IF;
  RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.protect_reward_columns() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS rewards_protect_columns ON public.rewards;
CREATE TRIGGER rewards_protect_columns BEFORE UPDATE ON public.rewards
  FOR EACH ROW EXECUTE FUNCTION public.protect_reward_columns();

CREATE POLICY "rewards_claim_own" ON public.rewards FOR UPDATE TO authenticated
  USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- Payments: owner may attach proof while pending
CREATE OR REPLACE FUNCTION public.protect_payment_columns()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.has_role(auth.uid(), 'admin') THEN
    NEW.user_id          := OLD.user_id;
    NEW.tournament_id    := OLD.tournament_id;
    NEW.amount           := OLD.amount;
    NEW.status           := OLD.status;
    NEW.verified_by      := OLD.verified_by;
    NEW.verified_at      := OLD.verified_at;
    NEW.rejection_reason := OLD.rejection_reason;
  END IF;
  RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.protect_payment_columns() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS payments_protect_columns ON public.payments;
CREATE TRIGGER payments_protect_columns BEFORE UPDATE ON public.payments
  FOR EACH ROW EXECUTE FUNCTION public.protect_payment_columns();

CREATE POLICY "payments_attach_proof_own" ON public.payments FOR UPDATE TO authenticated
  USING (auth.uid() = user_id AND status = 'pending') WITH CHECK (auth.uid() = user_id);