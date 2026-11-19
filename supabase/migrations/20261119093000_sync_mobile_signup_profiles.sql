-- Keep mobile signups visible in Admin User Management, which reads profiles.
CREATE FUNCTION public.insert_mobile_signup_profile(
  signup_id uuid,
  signup_email text,
  signup_metadata jsonb,
  signup_created_at timestamptz
)
RETURNS void
LANGUAGE sql
SET search_path = ''
AS $$
  INSERT INTO public.profiles (
    user_id, name, email, mobile_number, user_type, created_at
  )
  SELECT
    signup_id,
    COALESCE(
      NULLIF(btrim(signup_metadata ->> 'full_name'), ''),
      split_part(signup_email, '@', 1)
    ),
    signup_email,
    CASE
      WHEN signup_metadata ->> 'mobile_number' ~ '^09[0-9]{9}$'
      THEN signup_metadata ->> 'mobile_number'
    END,
    CASE
      WHEN mobile_user_type IN ('Student', 'Driver', 'Vendor', 'Construction worker')
      THEN mobile_user_type
    END,
    COALESCE(signup_created_at, now())
  FROM (
    -- Older mobile builds stored the user type in the role metadata field.
    SELECT COALESCE(
      signup_metadata ->> 'user_type',
      signup_metadata ->> 'role'
    ) AS mobile_user_type
  ) AS signup
  WHERE NULLIF(signup_email, '') IS NOT NULL
    AND signup_metadata ?& ARRAY['full_name', 'mobile_number']
  ON CONFLICT DO NOTHING;
$$;

REVOKE EXECUTE ON FUNCTION public.insert_mobile_signup_profile(uuid, text, jsonb, timestamptz)
  FROM PUBLIC, anon, authenticated;

CREATE FUNCTION public.sync_mobile_signup_profile()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  PERFORM public.insert_mobile_signup_profile(
    NEW.id, NEW.email, NEW.raw_user_meta_data, NEW.created_at
  );
  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.sync_mobile_signup_profile()
  FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_sync_mobile_signup_profile
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.sync_mobile_signup_profile();

-- Backfill missing profiles while preserving existing profiles and logged deletions.
SELECT public.insert_mobile_signup_profile(
  account.id, account.email, account.raw_user_meta_data, account.created_at
)
FROM auth.users AS account
WHERE account.deleted_at IS NULL
  AND NULLIF(account.email, '') IS NOT NULL
  AND account.raw_user_meta_data ?& ARRAY['full_name', 'mobile_number']
  AND NOT EXISTS (
    SELECT 1 FROM public.profiles AS profile WHERE profile.user_id = account.id
  )
  AND NOT EXISTS (
    SELECT 1
    FROM public.activity_logs AS log
    WHERE log.action = 'Deleted user'
      AND lower(log.target) = lower(account.email)
      AND (account.created_at IS NULL OR log.created_at >= account.created_at)
  );
