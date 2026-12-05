-- =============================================================================
-- Migration 005: Immutable Login/Logout Activity Audit Trail (Who, When, Where)
-- Safe to re-run (uses IF NOT EXISTS, DROP POLICY IF EXISTS, CREATE OR REPLACE).
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.login_audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  user_email TEXT NOT NULL,
  user_full_name TEXT NOT NULL,
  user_role public.user_role NOT NULL,
  event_type TEXT NOT NULL DEFAULT 'login' CHECK (event_type IN ('login', 'logout')),
  platform TEXT NOT NULL DEFAULT 'Unknown',
  device_info TEXT,
  location_label TEXT NOT NULL DEFAULT 'EJBL App',
  logged_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_login_audit_logs_logged_at
  ON public.login_audit_logs (logged_at DESC);

ALTER TABLE public.login_audit_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "login_audit_select_admin" ON public.login_audit_logs;
CREATE POLICY "login_audit_select_admin" ON public.login_audit_logs
  FOR SELECT USING (public.current_user_role() = 'admin');

-- Strictly immutable: no direct INSERT / UPDATE / DELETE policies on login_audit_logs.
-- All entries must execute via public.log_user_activity().

CREATE OR REPLACE FUNCTION public.log_user_activity(
  p_event_type TEXT DEFAULT 'login',
  p_platform TEXT DEFAULT 'Unknown',
  p_device_info TEXT DEFAULT NULL,
  p_location_label TEXT DEFAULT 'EJBL App'
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_profile RECORD;
  v_email TEXT;
  v_event TEXT := LOWER(TRIM(COALESCE(p_event_type, 'login')));
  v_log_id UUID;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authenticated session required to record activity';
  END IF;

  SELECT id, full_name, role, is_active
  INTO v_profile
  FROM public.profiles
  WHERE id = v_uid;

  IF NOT FOUND OR NOT v_profile.is_active THEN
    RAISE EXCEPTION 'Active user profile not found';
  END IF;

  IF v_event NOT IN ('login', 'logout') THEN
    RAISE EXCEPTION 'Invalid event_type: % (expected login or logout)', v_event;
  END IF;

  SELECT COALESCE(email, '') INTO v_email
  FROM auth.users
  WHERE id = v_uid;

  INSERT INTO public.login_audit_logs (
    user_id,
    user_email,
    user_full_name,
    user_role,
    event_type,
    platform,
    device_info,
    location_label
  ) VALUES (
    v_uid,
    COALESCE(v_email, ''),
    v_profile.full_name,
    v_profile.role,
    v_event,
    COALESCE(NULLIF(TRIM(p_platform), ''), 'Unknown'),
    NULLIF(TRIM(COALESCE(p_device_info, '')), ''),
    COALESCE(NULLIF(TRIM(p_location_label), ''), 'EJBL App')
  )
  RETURNING id INTO v_log_id;

  RETURN v_log_id;
END;
$$;

REVOKE ALL ON FUNCTION public.log_user_activity(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.log_user_activity(TEXT, TEXT, TEXT, TEXT) TO authenticated;
