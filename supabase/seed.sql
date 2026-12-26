-- seed.sql
-- Optional development/beta seed data (keep separate from production)

-- Ensure Staff Room exists
SELECT public.ensure_staff_group();

-- Configurable example subjects (Chinese is 600,000 LAK; others set to 0 until admin configures)
INSERT INTO public.subjects (name, description, price_lak, is_active)
VALUES
  ('Chinese', 'Mandarin Chinese language and conversation', 600000, true),
  ('English', 'General English communication and grammar', 0, true),
  ('Mathematics', 'Core mathematics and problem solving', 0, true),
  ('Physics', 'Mechanics, electricity, and modern physics', 0, true),
  ('Chemistry', 'General and organic chemistry', 0, true)
ON CONFLICT (name) DO NOTHING;

-- Example classes for English & Chinese
INSERT INTO public.classes (subject_id, name, room, is_active)
SELECT id, 'Class A', 'Room 101', true FROM public.subjects WHERE name = 'English'
ON CONFLICT (subject_id, name) DO NOTHING;

INSERT INTO public.classes (subject_id, name, room, is_active)
SELECT id, 'Class B', 'Room 102', true FROM public.subjects WHERE name = 'English'
ON CONFLICT (subject_id, name) DO NOTHING;

INSERT INTO public.classes (subject_id, name, room, is_active)
SELECT id, 'Class A', 'Room 201', true FROM public.subjects WHERE name = 'Chinese'
ON CONFLICT (subject_id, name) DO NOTHING;

-- Example recurring schedules (Mon/Wed/Fri)
INSERT INTO public.class_schedules (class_id, day_of_week, start_time, end_time)
SELECT c.id, d.dow, TIME '08:30:00', TIME '10:00:00'
FROM public.classes c
JOIN public.subjects s ON s.id = c.subject_id
CROSS JOIN (VALUES (1), (3), (5)) AS d(dow)
WHERE s.name = 'English' AND c.name = 'Class A'
  AND NOT EXISTS (
    SELECT 1 FROM public.class_schedules cs
    WHERE cs.class_id = c.id AND cs.day_of_week = d.dow
  );

INSERT INTO public.class_schedules (class_id, day_of_week, start_time, end_time)
SELECT c.id, d.dow, TIME '17:30:00', TIME '19:00:00'
FROM public.classes c
JOIN public.subjects s ON s.id = c.subject_id
CROSS JOIN (VALUES (2), (4)) AS d(dow)
WHERE s.name = 'Chinese' AND c.name = 'Class A'
  AND NOT EXISTS (
    SELECT 1 FROM public.class_schedules cs
    WHERE cs.class_id = c.id AND cs.day_of_week = d.dow
  );

-- Trusted initial Admin creation template:
-- 1. Create the user in Supabase Auth (Dashboard -> Authentication -> Users -> Add user)
-- 2. Copy their UUID and run:
-- INSERT INTO public.profiles (id, public_id, first_name, last_name, role, phone_e164, is_active)
-- VALUES ('<AUTH_USER_UUID>', '01AD', 'School', 'Admin', 'admin', '+8562000000000', true);
