-- Public read buckets
CREATE POLICY "public_media_read" ON storage.objects FOR SELECT
  USING (bucket_id IN ('avatars','status-media','tournament-images','reels'));

CREATE POLICY "public_media_insert" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id IN ('avatars','status-media','reels'));

CREATE POLICY "public_media_update_own" ON storage.objects FOR UPDATE TO authenticated
  USING (bucket_id IN ('avatars','status-media','reels') AND owner = auth.uid());

CREATE POLICY "public_media_delete_own" ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id IN ('avatars','status-media','reels') AND owner = auth.uid());

-- Tournament images: admins only for writes
CREATE POLICY "tournament_images_admin_write" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'tournament-images' AND public.has_role(auth.uid(),'admin'));
CREATE POLICY "tournament_images_admin_update" ON storage.objects FOR UPDATE TO authenticated
  USING (bucket_id = 'tournament-images' AND public.has_role(auth.uid(),'admin'));
CREATE POLICY "tournament_images_admin_delete" ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'tournament-images' AND public.has_role(auth.uid(),'admin'));

-- Payment screenshots (private)
CREATE POLICY "screenshots_owner_read" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'screenshots' AND (owner = auth.uid() OR public.has_role(auth.uid(),'admin')));
CREATE POLICY "screenshots_owner_write" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'screenshots');
CREATE POLICY "screenshots_owner_delete" ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'screenshots' AND (owner = auth.uid() OR public.has_role(auth.uid(),'admin')));

-- Message attachments (private)
CREATE POLICY "messages_owner_read" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'messages' AND owner = auth.uid());
CREATE POLICY "messages_owner_write" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'messages');
CREATE POLICY "messages_owner_delete" ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'messages' AND owner = auth.uid());

-- Backups (admin only)
CREATE POLICY "backups_admin_read" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'backups' AND public.has_role(auth.uid(),'admin'));
CREATE POLICY "backups_admin_write" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'backups' AND public.has_role(auth.uid(),'admin'));
CREATE POLICY "backups_admin_delete" ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'backups' AND public.has_role(auth.uid(),'admin'));

-- Lock down helper functions from anonymous callers
REVOKE EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) FROM anon;
REVOKE EXECUTE ON FUNCTION public.is_squad_member(uuid, uuid) FROM anon;
REVOKE EXECUTE ON FUNCTION public.is_squad_captain(uuid, uuid) FROM anon;
REVOKE EXECUTE ON FUNCTION public.is_squad_officer(uuid, uuid) FROM anon;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.update_updated_at_column() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_squad_invite_response() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.notify_squad_invite() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.add_captain_as_member() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_new_squad_message() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.notify_join_request() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_join_request_response() FROM anon, authenticated;