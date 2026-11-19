-- HeatAlert: make Auth registrations visible in Admin > User Management.
-- Apply via Supabase migrations / SQL Editor using a database-owner role.
-- Never derive a privileged role from client-controlled user metadata.

CREATE OR REPLACE FUNCTION public.create_profile_for_auth_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  -- profiles.email is NOT NULL; this app registers by email.
  IF NEW.email IS NULL OR btrim(NEW.email) = '' THEN
    RETURN NEW;
  END IF;

  INSERT INTO public.profiles (
    user_id,
    name,
    email,
    mobile_number,
    user_type,
    role,
    status
  )
  VALUES (
    NEW.id,
    COALESCE(
      NULLIF(btrim(NEW.raw_user_meta_data ->> 'full_name'), ''),
      NULLIF(btrim(NEW.raw_user_meta_data ->> 'name'), ''),
      NULLIF(split_part(NEW.email, '@', 1), ''),
      'HeatAlert User'
    ),
    NEW.email,
    CASE
      WHEN (NEW.raw_user_meta_data ->> 'mobile_number') ~ '^09[0-9]{9}$'
        THEN NEW.raw_user_meta_data ->> 'mobile_number'
      ELSE NULL
    END,
    CASE
      WHEN (NEW.raw_user_meta_data ->> 'user_type') IN
        ('Student', 'Driver', 'Vendor', 'Construction worker')
        THEN NEW.raw_user_meta_data ->> 'user_type'
      ELSE NULL
    END,
    'User',
    'Active'
  )
  ON CONFLICT (user_id) DO NOTHING;

  RETURN NEW;
END;
$$;

-- This function is for the auth.users trigger, not a client-callable RPC.
REVOKE ALL ON FUNCTION public.create_profile_for_auth_user() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.create_profile_for_auth_user() FROM anon, authenticated;

DROP TRIGGER IF EXISTS on_heatalert_auth_user_created ON auth.users;
CREATE TRIGGER on_heatalert_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.create_profile_for_auth_user();

-- Backfill accounts that registered before the trigger existed.
-- Existing profiles (including Admin/Moderator roles and preferences) are untouched.
INSERT INTO public.profiles (
  user_id, name, email, mobile_number, user_type, role, status
)
SELECT
  u.id,
  COALESCE(
    NULLIF(btrim(u.raw_user_meta_data ->> 'full_name'), ''),
    NULLIF(btrim(u.raw_user_meta_data ->> 'name'), ''),
    NULLIF(split_part(u.email, '@', 1), ''),
    'HeatAlert User'
  ),
  u.email,
  CASE
    WHEN (u.raw_user_meta_data ->> 'mobile_number') ~ '^09[0-9]{9}$'
      THEN u.raw_user_meta_data ->> 'mobile_number'
    ELSE NULL
  END,
  CASE
    WHEN (u.raw_user_meta_data ->> 'user_type') IN
      ('Student', 'Driver', 'Vendor', 'Construction worker')
      THEN u.raw_user_meta_data ->> 'user_type'
    ELSE NULL
  END,
  'User',
  'Active'
FROM auth.users AS u
WHERE u.email IS NOT NULL
  AND btrim(u.email) <> ''
  AND NOT EXISTS (
    SELECT 1 FROM public.profiles AS p WHERE p.user_id = u.id
  )
ON CONFLICT (user_id) DO NOTHING;
