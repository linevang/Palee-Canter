-- 0002_rls_and_functions.sql
-- Helper functions, triggers, RLS policies, and trusted RPCs

-- Helper: check current user's role safely
CREATE OR REPLACE FUNCTION public.current_user_role()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT role FROM public.profiles WHERE id = auth.uid() AND is_active = true;
$$;

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND role = 'admin' AND is_active = true
  );
$$;

CREATE OR REPLACE FUNCTION public.is_active_user()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND is_active = true
  );
$$;

-- Updated_at trigger
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_profiles_updated BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_subjects_updated BEFORE UPDATE ON public.subjects FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_classes_updated BEFORE UPDATE ON public.classes FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_schedules_updated BEFORE UPDATE ON public.class_schedules FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_posts_updated BEFORE UPDATE ON public.posts FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_comments_updated BEFORE UPDATE ON public.comments FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_chat_groups_updated BEFORE UPDATE ON public.chat_groups FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Ensure single Staff Room group exists
CREATE OR REPLACE FUNCTION public.ensure_staff_group()
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_group_id UUID;
BEGIN
  SELECT id INTO v_group_id FROM public.chat_groups WHERE group_type = 'staff' LIMIT 1;
  IF v_group_id IS NULL THEN
    INSERT INTO public.chat_groups (group_type, class_id, name)
    VALUES ('staff', NULL, 'Staff Room')
    ON CONFLICT DO NOTHING
    RETURNING id INTO v_group_id;
    IF v_group_id IS NULL THEN
      SELECT id INTO v_group_id FROM public.chat_groups WHERE group_type = 'staff' LIMIT 1;
    END IF;
  END IF;
  RETURN v_group_id;
END;
$$;

-- Sync a single user into/out of staff group
CREATE OR REPLACE FUNCTION public.sync_user_staff_membership(p_user_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_staff_group_id UUID;
  v_role TEXT;
  v_active BOOLEAN;
BEGIN
  v_staff_group_id := public.ensure_staff_group();
  SELECT role, is_active INTO v_role, v_active FROM public.profiles WHERE id = p_user_id;

  IF v_active IS TRUE AND v_role IN ('admin', 'teacher') THEN
    INSERT INTO public.chat_members (group_id, user_id, role_in_group)
    VALUES (v_staff_group_id, p_user_id, v_role)
    ON CONFLICT (group_id, user_id) DO UPDATE SET role_in_group = EXCLUDED.role_in_group;
  ELSE
    DELETE FROM public.chat_members WHERE group_id = v_staff_group_id AND user_id = p_user_id;
  END IF;
END;
$$;

-- Auto-create class chat group on class insert (idempotent)
CREATE OR REPLACE FUNCTION public.handle_class_created()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_subject_name TEXT;
  v_group_name TEXT;
BEGIN
  SELECT name INTO v_subject_name FROM public.subjects WHERE id = NEW.subject_id;
  v_group_name := COALESCE(v_subject_name, 'Class') || ' – ' || NEW.name;

  INSERT INTO public.chat_groups (group_type, class_id, name)
  VALUES ('class', NEW.id, v_group_name)
  ON CONFLICT (class_id) DO NOTHING;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_class_created
AFTER INSERT ON public.classes
FOR EACH ROW EXECUTE FUNCTION public.handle_class_created();

-- Sync class student into class chat group
CREATE OR REPLACE FUNCTION public.handle_class_student_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_group_id UUID;
BEGIN
  IF TG_OP = 'INSERT' THEN
    SELECT id INTO v_group_id FROM public.chat_groups WHERE class_id = NEW.class_id;
    IF v_group_id IS NOT NULL THEN
      INSERT INTO public.chat_members (group_id, user_id, role_in_group)
      VALUES (v_group_id, NEW.student_id, 'member')
      ON CONFLICT (group_id, user_id) DO NOTHING;
    END IF;
    RETURN NEW;
  ELSIF TG_OP = 'DELETE' THEN
    SELECT id INTO v_group_id FROM public.chat_groups WHERE class_id = OLD.class_id;
    IF v_group_id IS NOT NULL THEN
      -- Only remove if not also assigned as teacher in same class
      IF NOT EXISTS (
        SELECT 1 FROM public.class_teachers
        WHERE class_id = OLD.class_id AND teacher_id = OLD.student_id
      ) THEN
        DELETE FROM public.chat_members WHERE group_id = v_group_id AND user_id = OLD.student_id;
      END IF;
    END IF;
    RETURN OLD;
  END IF;
  RETURN NULL;
END;
$$;

CREATE TRIGGER trg_class_student_change
AFTER INSERT OR DELETE ON public.class_students
FOR EACH ROW EXECUTE FUNCTION public.handle_class_student_change();

-- Sync class teacher into class chat group
CREATE OR REPLACE FUNCTION public.handle_class_teacher_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_group_id UUID;
BEGIN
  IF TG_OP = 'INSERT' THEN
    SELECT id INTO v_group_id FROM public.chat_groups WHERE class_id = NEW.class_id;
    IF v_group_id IS NOT NULL THEN
      INSERT INTO public.chat_members (group_id, user_id, role_in_group)
      VALUES (v_group_id, NEW.teacher_id, 'teacher')
      ON CONFLICT (group_id, user_id) DO UPDATE SET role_in_group = 'teacher';
    END IF;
    RETURN NEW;
  ELSIF TG_OP = 'DELETE' THEN
    SELECT id INTO v_group_id FROM public.chat_groups WHERE class_id = OLD.class_id;
    IF v_group_id IS NOT NULL THEN
      IF NOT EXISTS (
        SELECT 1 FROM public.class_students
        WHERE class_id = OLD.class_id AND student_id = OLD.teacher_id
      ) THEN
        DELETE FROM public.chat_members WHERE group_id = v_group_id AND user_id = OLD.teacher_id;
      END IF;
    END IF;
    RETURN OLD;
  END IF;
  RETURN NULL;
END;
$$;

CREATE TRIGGER trg_class_teacher_change
AFTER INSERT OR DELETE ON public.class_teachers
FOR EACH ROW EXECUTE FUNCTION public.handle_class_teacher_change();

-- Sync profile role/active changes to staff & class groups
CREATE OR REPLACE FUNCTION public.handle_profile_membership_sync()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  PERFORM public.sync_user_staff_membership(NEW.id);

  IF NEW.is_active = false AND OLD.is_active = true THEN
    DELETE FROM public.chat_members WHERE user_id = NEW.id;
    DELETE FROM public.class_students WHERE student_id = NEW.id;
    DELETE FROM public.class_teachers WHERE teacher_id = NEW.id;
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_profile_membership_sync
AFTER INSERT OR UPDATE OF role, is_active ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.handle_profile_membership_sync();

-- ==========================================
-- ROW LEVEL SECURITY (RLS)
-- ==========================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subjects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.class_students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.class_teachers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.class_schedules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.post_likes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.message_reads ENABLE ROW LEVEL SECURITY;

-- Profiles: users can read own full profile (including phone); admin can read all
CREATE POLICY "profiles_select_own_or_admin" ON public.profiles
  FOR SELECT TO authenticated
  USING (id = auth.uid() OR public.is_admin());

-- Users can update only permitted personal fields on their own profile
CREATE POLICY "profiles_update_own" ON public.profiles
  FOR UPDATE TO authenticated
  USING (id = auth.uid() AND is_active = true)
  WITH CHECK (
    id = auth.uid()
    AND role = (SELECT role FROM public.profiles WHERE id = auth.uid())
    AND public_id = (SELECT public_id FROM public.profiles WHERE id = auth.uid())
    AND is_active = (SELECT is_active FROM public.profiles WHERE id = auth.uid())
  );

CREATE POLICY "profiles_admin_update" ON public.profiles
  FOR UPDATE TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Subjects: active users can read active subjects; admins can manage all
CREATE POLICY "subjects_select" ON public.subjects
  FOR SELECT TO authenticated
  USING (public.is_active_user() AND (is_active = true OR public.is_admin()));

CREATE POLICY "subjects_admin_all" ON public.subjects
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Classes: admins see all; teachers see assigned; students see enrolled
CREATE POLICY "classes_select" ON public.classes
  FOR SELECT TO authenticated
  USING (
    public.is_admin()
    OR EXISTS (SELECT 1 FROM public.class_teachers ct WHERE ct.class_id = id AND ct.teacher_id = auth.uid())
    OR EXISTS (SELECT 1 FROM public.class_students cs WHERE cs.class_id = id AND cs.student_id = auth.uid())
  );

CREATE POLICY "classes_admin_all" ON public.classes
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Class students: admin sees all; student sees own; teacher sees students in their classes
CREATE POLICY "class_students_select" ON public.class_students
  FOR SELECT TO authenticated
  USING (
    public.is_admin()
    OR student_id = auth.uid()
    OR EXISTS (SELECT 1 FROM public.class_teachers ct WHERE ct.class_id = class_id AND ct.teacher_id = auth.uid())
  );

CREATE POLICY "class_students_admin_all" ON public.class_students
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Class teachers: admin sees all; teacher sees own; student sees teacher of enrolled class
CREATE POLICY "class_teachers_select" ON public.class_teachers
  FOR SELECT TO authenticated
  USING (
    public.is_admin()
    OR teacher_id = auth.uid()
    OR EXISTS (SELECT 1 FROM public.class_students cs WHERE cs.class_id = class_id AND cs.student_id = auth.uid())
  );

CREATE POLICY "class_teachers_admin_all" ON public.class_teachers
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Class schedules: admin sees all; teacher sees assigned; student sees enrolled
CREATE POLICY "class_schedules_select" ON public.class_schedules
  FOR SELECT TO authenticated
  USING (
    public.is_admin()
    OR EXISTS (SELECT 1 FROM public.class_teachers ct WHERE ct.class_id = class_id AND ct.teacher_id = auth.uid())
    OR EXISTS (SELECT 1 FROM public.class_students cs WHERE cs.class_id = class_id AND cs.student_id = auth.uid())
  );

CREATE POLICY "class_schedules_admin_all" ON public.class_schedules
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Posts: all active authenticated users can read; only admin can create/update/delete
CREATE POLICY "posts_select" ON public.posts
  FOR SELECT TO authenticated
  USING (public.is_active_user());

CREATE POLICY "posts_admin_insert" ON public.posts
  FOR INSERT TO authenticated
  WITH CHECK (public.is_admin() AND author_id = auth.uid());

CREATE POLICY "posts_admin_delete" ON public.posts
  FOR DELETE TO authenticated
  USING (public.is_admin());

CREATE POLICY "posts_admin_update" ON public.posts
  FOR UPDATE TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Post likes: active users can read and toggle their own likes
CREATE POLICY "post_likes_select" ON public.post_likes
  FOR SELECT TO authenticated
  USING (public.is_active_user());

CREATE POLICY "post_likes_insert" ON public.post_likes
  FOR INSERT TO authenticated
  WITH CHECK (public.is_active_user() AND user_id = auth.uid());

CREATE POLICY "post_likes_delete" ON public.post_likes
  FOR DELETE TO authenticated
  USING (user_id = auth.uid() OR public.is_admin());

-- Comments: active users can read and insert own; author or admin can delete
CREATE POLICY "comments_select" ON public.comments
  FOR SELECT TO authenticated
  USING (public.is_active_user());

CREATE POLICY "comments_insert" ON public.comments
  FOR INSERT TO authenticated
  WITH CHECK (public.is_active_user() AND author_id = auth.uid());

CREATE POLICY "comments_delete" ON public.comments
  FOR DELETE TO authenticated
  USING (author_id = auth.uid() OR public.is_admin());

-- Chat groups: members or admin can view; assigned teacher can rename own class group; admin can manage
CREATE POLICY "chat_groups_select" ON public.chat_groups
  FOR SELECT TO authenticated
  USING (
    public.is_admin()
    OR (
      EXISTS (SELECT 1 FROM public.chat_members cm WHERE cm.group_id = id AND cm.user_id = auth.uid())
      AND (group_type <> 'staff' OR public.current_user_role() IN ('admin', 'teacher'))
    )
  );

CREATE POLICY "chat_groups_teacher_rename" ON public.chat_groups
  FOR UPDATE TO authenticated
  USING (
    group_type = 'class'
    AND EXISTS (
      SELECT 1 FROM public.class_teachers ct
      WHERE ct.class_id = chat_groups.class_id AND ct.teacher_id = auth.uid()
    )
  )
  WITH CHECK (group_type = 'class');

CREATE POLICY "chat_groups_admin_all" ON public.chat_groups
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Chat members: members can see group roster; admin can manage
CREATE POLICY "chat_members_select" ON public.chat_members
  FOR SELECT TO authenticated
  USING (
    public.is_admin()
    OR EXISTS (SELECT 1 FROM public.chat_members cm WHERE cm.group_id = group_id AND cm.user_id = auth.uid())
  );

CREATE POLICY "chat_members_admin_all" ON public.chat_members
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Messages: only group members (and never students in staff group)
CREATE POLICY "messages_select" ON public.messages
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.chat_members cm
      JOIN public.chat_groups cg ON cg.id = cm.group_id
      WHERE cm.group_id = messages.group_id
        AND cm.user_id = auth.uid()
        AND (cg.group_type <> 'staff' OR public.current_user_role() IN ('admin', 'teacher'))
    )
  );

CREATE POLICY "messages_insert" ON public.messages
  FOR INSERT TO authenticated
  WITH CHECK (
    sender_id = auth.uid()
    AND public.is_active_user()
    AND EXISTS (
      SELECT 1 FROM public.chat_members cm
      JOIN public.chat_groups cg ON cg.id = cm.group_id
      WHERE cm.group_id = messages.group_id
        AND cm.user_id = auth.uid()
        AND (cg.group_type <> 'staff' OR public.current_user_role() IN ('admin', 'teacher'))
    )
  );

-- Message reads: user can read/upsert their own read cursors
CREATE POLICY "message_reads_own" ON public.message_reads
  FOR ALL TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- ==========================================
-- TRUSTED RPCs
-- ==========================================

-- 1. Check public ID uniqueness without exposing any user data
CREATE OR REPLACE FUNCTION public.check_public_id_available(p_public_id TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT NOT EXISTS (
    SELECT 1 FROM public.profiles WHERE public_id = upper(p_public_id)
  );
$$;

GRANT EXECUTE ON FUNCTION public.check_public_id_available(TEXT) TO anon, authenticated;

-- 2. Complete student registration after OTP verification (idempotent)
CREATE OR REPLACE FUNCTION public.complete_student_registration(
  p_first_name TEXT,
  p_last_name TEXT,
  p_public_id TEXT,
  p_phone_e164 TEXT
)
RETURNS public.profiles
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_existing public.profiles;
  v_created public.profiles;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  SELECT * INTO v_existing FROM public.profiles WHERE id = v_uid;
  IF FOUND THEN
    RETURN v_existing;
  END IF;

  INSERT INTO public.profiles (
    id, public_id, first_name, last_name, role, phone_e164, is_active
  )
  VALUES (
    v_uid,
    upper(trim(p_public_id)),
    trim(p_first_name),
    trim(p_last_name),
    'student',
    trim(p_phone_e164),
    true
  )
  RETURNING * INTO v_created;

  RETURN v_created;
END;
$$;

GRANT EXECUTE ON FUNCTION public.complete_student_registration(TEXT, TEXT, TEXT, TEXT) TO authenticated;

-- 3. Admin role change (student <-> teacher)
CREATE OR REPLACE FUNCTION public.admin_change_user_role(
  p_user_id UUID,
  p_new_role TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_old_role TEXT;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Only admins can change user roles';
  END IF;

  IF p_new_role NOT IN ('student', 'teacher') THEN
    RAISE EXCEPTION 'Role can only be changed between student and teacher';
  END IF;

  SELECT role INTO v_old_role FROM public.profiles WHERE id = p_user_id;
  IF v_old_role IS NULL THEN
    RAISE EXCEPTION 'User not found';
  END IF;
  IF v_old_role = 'admin' THEN
    RAISE EXCEPTION 'Cannot demote an admin account from this action';
  END IF;
  IF v_old_role = p_new_role THEN
    RETURN;
  END IF;

  IF p_new_role = 'teacher' THEN
    DELETE FROM public.class_students WHERE student_id = p_user_id;
  ELSIF p_new_role = 'student' THEN
    DELETE FROM public.class_teachers WHERE teacher_id = p_user_id;
  END IF;

  UPDATE public.profiles SET role = p_new_role WHERE id = p_user_id;
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_change_user_role(UUID, TEXT) TO authenticated;

-- 4. Admin deactivate user (beta-safe replacement for Auth deletion)
CREATE OR REPLACE FUNCTION public.admin_deactivate_user(p_user_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_target_role TEXT;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Only admins can deactivate accounts';
  END IF;
  IF p_user_id = auth.uid() THEN
    RAISE EXCEPTION 'Cannot deactivate your own admin account';
  END IF;

  SELECT role INTO v_target_role FROM public.profiles WHERE id = p_user_id;
  IF v_target_role = 'admin' THEN
    RAISE EXCEPTION 'Cannot deactivate an admin account';
  END IF;

  UPDATE public.profiles
  SET is_active = false, deactivated_at = now()
  WHERE id = p_user_id;
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_deactivate_user(UUID) TO authenticated;

-- 5. Admin dashboard exact aggregate counts (Asia/Vientiane today)
CREATE OR REPLACE FUNCTION public.admin_dashboard_counts()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today DATE := (now() AT TIME ZONE 'Asia/Vientiane')::date;
  v_dow SMALLINT := EXTRACT(ISODOW FROM (now() AT TIME ZONE 'Asia/Vientiane'))::smallint;
  v_students INTEGER;
  v_teachers INTEGER;
  v_active_subjects INTEGER;
  v_active_classes INTEGER;
  v_today_schedules INTEGER;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  SELECT count(*) INTO v_students FROM public.profiles WHERE role = 'student' AND is_active = true;
  SELECT count(*) INTO v_teachers FROM public.profiles WHERE role = 'teacher' AND is_active = true;
  SELECT count(*) INTO v_active_subjects FROM public.subjects WHERE is_active = true;
  SELECT count(*) INTO v_active_classes FROM public.classes WHERE is_active = true;
  SELECT count(*) INTO v_today_schedules
  FROM public.class_schedules cs
  JOIN public.classes c ON c.id = cs.class_id
  WHERE c.is_active = true
    AND (cs.specific_date = v_today OR cs.day_of_week = v_dow);

  RETURN jsonb_build_object(
    'students', v_students,
    'teachers', v_teachers,
    'active_subjects', v_active_subjects,
    'active_classes', v_active_classes,
    'today_scheduled_classes', v_today_schedules
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_dashboard_counts() TO authenticated;

-- 6. Check schedule conflicts for class or assigned teachers
CREATE OR REPLACE FUNCTION public.check_schedule_conflicts(
  p_class_id UUID,
  p_day_of_week SMALLINT,
  p_specific_date DATE,
  p_start_time TIME,
  p_end_time TIME,
  p_exclude_schedule_id UUID DEFAULT NULL
)
RETURNS TABLE(conflict_type TEXT, description TEXT)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Class overlap
  RETURN QUERY
  SELECT
    'class'::TEXT,
    ('Overlaps with existing schedule for this class (' || to_char(cs.start_time, 'HH24:MI') || ' - ' || to_char(cs.end_time, 'HH24:MI') || ')')::TEXT
  FROM public.class_schedules cs
  WHERE cs.class_id = p_class_id
    AND (p_exclude_schedule_id IS NULL OR cs.id <> p_exclude_schedule_id)
    AND (
      (p_day_of_week IS NOT NULL AND cs.day_of_week = p_day_of_week)
      OR (p_specific_date IS NOT NULL AND cs.specific_date = p_specific_date)
    )
    AND cs.start_time < p_end_time
    AND cs.end_time > p_start_time;

  -- Teacher overlap
  RETURN QUERY
  SELECT
    'teacher'::TEXT,
    (p.first_name || ' ' || p.last_name || ' is already scheduled in ' || s.name || ' – ' || c.name || ' (' || to_char(cs.start_time, 'HH24:MI') || ' - ' || to_char(cs.end_time, 'HH24:MI') || ')')::TEXT
  FROM public.class_teachers target_ct
  JOIN public.class_teachers other_ct ON other_ct.teacher_id = target_ct.teacher_id AND other_ct.class_id <> p_class_id
  JOIN public.class_schedules cs ON cs.class_id = other_ct.class_id
  JOIN public.classes c ON c.id = cs.class_id
  JOIN public.subjects s ON s.id = c.subject_id
  JOIN public.profiles p ON p.id = target_ct.teacher_id
  WHERE target_ct.class_id = p_class_id
    AND (p_exclude_schedule_id IS NULL OR cs.id <> p_exclude_schedule_id)
    AND (
      (p_day_of_week IS NOT NULL AND cs.day_of_week = p_day_of_week)
      OR (p_specific_date IS NOT NULL AND cs.specific_date = p_specific_date)
    )
    AND cs.start_time < p_end_time
    AND cs.end_time > p_start_time;
END;
$$;

GRANT EXECUTE ON FUNCTION public.check_schedule_conflicts(UUID, SMALLINT, DATE, TIME, TIME, UUID) TO authenticated;
