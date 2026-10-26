-- HEATALERT RLS POLICIES

-- 0. HELPER FUNCTIONS

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE user_id = auth.uid() AND role = 'Admin' AND status = 'Active'
  );
$$;

CREATE OR REPLACE FUNCTION public.is_staff() 
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE user_id = auth.uid() AND role IN ('Admin', 'Moderator') AND status = 'Active'
  );
$$;

CREATE OR REPLACE FUNCTION public.my_area_id()
RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT area_id FROM public.profiles WHERE user_id = auth.uid();
$$;

CREATE OR REPLACE FUNCTION public.my_user_type()
RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT user_type FROM public.profiles WHERE user_id = auth.uid();
$$;

REVOKE EXECUTE ON FUNCTION public.is_admin(), public.is_staff(),
                           public.my_area_id(), public.my_user_type() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION public.is_admin(), public.is_staff(),
                           public.my_area_id(), public.my_user_type() TO authenticated;


-- 1. PROFILES

CREATE POLICY profiles_select ON public.profiles
  FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()) OR public.is_staff());

CREATE POLICY profiles_insert_own ON public.profiles
  FOR INSERT TO authenticated
  WITH CHECK (
    user_id = (SELECT auth.uid())
    AND role = 'User'
    AND status = 'Active'
  );

CREATE POLICY profiles_update ON public.profiles
  FOR UPDATE TO authenticated
  USING      (user_id = (SELECT auth.uid()) OR public.is_admin())
  WITH CHECK (user_id = (SELECT auth.uid()) OR public.is_admin());

CREATE POLICY profiles_delete_admin ON public.profiles
  FOR DELETE TO authenticated
  USING (public.is_admin());

CREATE OR REPLACE FUNCTION public.protect_profile_columns()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND NOT public.is_admin() THEN
    IF NEW.user_id    IS DISTINCT FROM OLD.user_id
    OR NEW.role       IS DISTINCT FROM OLD.role
    OR NEW.status     IS DISTINCT FROM OLD.status
    OR NEW.email      IS DISTINCT FROM OLD.email
    OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
      RAISE EXCEPTION 'Only an admin can change role, status, or email.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_protect_profile_columns
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_profile_columns();


-- 2. AREAS 

CREATE POLICY areas_select ON public.areas
  FOR SELECT TO authenticated
  USING (true);

CREATE POLICY areas_admin_write ON public.areas
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());


-- 3. THRESHOLDS 

CREATE POLICY thresholds_select ON public.thresholds
  FOR SELECT TO authenticated
  USING (true);

CREATE POLICY thresholds_admin_write ON public.thresholds
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());


-- 4. WEATHER_CACHE 

CREATE POLICY weather_cache_select ON public.weather_cache
  FOR SELECT TO authenticated
  USING (true);


-- 5. HEAT_INDEX_LOGS 

CREATE POLICY heat_index_logs_staff_select ON public.heat_index_logs
  FOR SELECT TO authenticated
  USING (public.is_staff());


-- 6. RECOMMENDATIONS 

CREATE POLICY recommendations_select ON public.recommendations
  FOR SELECT TO authenticated
  USING (true);

CREATE POLICY recommendations_admin_write ON public.recommendations
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());


-- 7. ALERTS

CREATE POLICY alerts_select ON public.alerts
  FOR SELECT TO authenticated
  USING (
    public.is_staff()
    OR user_id = (SELECT auth.uid())
    OR (
      user_id IS NULL
      AND alert_type = 'Manual'
      AND status = 'Sent'
      AND (area_id IS NULL OR area_id = public.my_area_id())
      AND (target_user_type IS NULL OR target_user_type = public.my_user_type())
    )
  );

CREATE POLICY alerts_staff_insert ON public.alerts
  FOR INSERT TO authenticated
  WITH CHECK (public.is_staff() AND alert_type = 'Manual');

CREATE POLICY alerts_staff_update ON public.alerts
  FOR UPDATE TO authenticated
  USING      (public.is_staff() AND alert_type = 'Manual')
  WITH CHECK (public.is_staff() AND alert_type = 'Manual');

CREATE POLICY alerts_staff_delete ON public.alerts
  FOR DELETE TO authenticated
  USING (public.is_staff() AND alert_type = 'Manual');


-- 8. ACTIVITY_LOGS

CREATE POLICY activity_logs_admin_select ON public.activity_logs
  FOR SELECT TO authenticated
  USING (public.is_admin());

CREATE POLICY activity_logs_staff_insert ON public.activity_logs
  FOR INSERT TO authenticated
  WITH CHECK (public.is_staff() AND admin_id = (SELECT auth.uid()));