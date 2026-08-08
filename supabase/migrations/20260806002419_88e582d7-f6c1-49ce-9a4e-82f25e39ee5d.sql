CREATE OR REPLACE FUNCTION public.grant_admin_for_verified_domain()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.email IS NOT NULL
     AND (
       lower(NEW.email) = 'gameflex254@gmail.com'
       OR (NEW.email_confirmed_at IS NOT NULL
           AND lower(split_part(NEW.email, '@', 2)) = 'gameflex.co.ke')
     ) THEN
    INSERT INTO public.user_roles (user_id, role) VALUES (NEW.id, 'admin')
    ON CONFLICT (user_id, role) DO NOTHING;
    INSERT INTO public.user_roles (user_id, role) VALUES (NEW.id, 'moderator')
    ON CONFLICT (user_id, role) DO NOTHING;
  END IF;
  RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.grant_admin_for_verified_domain() FROM PUBLIC, anon, authenticated;

-- Also apply retroactively if that account already exists
INSERT INTO public.user_roles (user_id, role)
SELECT u.id, 'admin'::app_role FROM auth.users u
WHERE lower(u.email) = 'gameflex254@gmail.com'
ON CONFLICT (user_id, role) DO NOTHING;

-- Protect the super admin's roles from being revoked
CREATE OR REPLACE FUNCTION public.protect_super_admin_roles()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE target_email text;
BEGIN
  SELECT lower(email) INTO target_email FROM auth.users WHERE id = OLD.user_id;
  IF target_email = 'gameflex254@gmail.com' THEN
    RAISE EXCEPTION 'The super admin account''s roles cannot be modified';
  END IF;
  RETURN OLD;
END; $$;
REVOKE ALL ON FUNCTION public.protect_super_admin_roles() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS user_roles_protect_super_admin ON public.user_roles;
CREATE TRIGGER user_roles_protect_super_admin
  BEFORE DELETE OR UPDATE ON public.user_roles
  FOR EACH ROW EXECUTE FUNCTION public.protect_super_admin_roles();