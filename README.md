# Palee School & Learning Center App

Flutter + Supabase application for managing school news, subjects (with LAK pricing), class schedules (`Asia/Vientiane`), enrollment, role-based navigation, and real-time class & staff group chats.

## Role Navigation

| Role | Bottom Tabs |
|---|---|
| Student | Home, Subjects, Message, Profile |
| Teacher | Home, Subjects, Message, Profile |
| Admin | Home, Check, Message, Profile |

## Supabase Setup

1. Create a Supabase project at <https://supabase.com>.
2. Run the SQL migrations in order in the Supabase SQL Editor (or via Supabase CLI):
   - `supabase/migrations/0001_initial_schema.sql`
   - `supabase/migrations/0002_rls_and_functions.sql`
   - `supabase/migrations/0003_realtime_and_storage.sql`
3. (Optional for Beta/Dev) Run `supabase/seed.sql` to create the Staff Room chat group and sample subjects/classes (`Chinese` at `600,000 ₭`, `English`, `Mathematics`, `Physics`, `Chemistry`).
4. **Initial Admin Account** (no public admin registration):
   - Create a user in **Supabase Dashboard -> Authentication -> Users**.
   - Insert their profile row with `role = 'admin'` using the SQL template at the bottom of `supabase/seed.sql`.
5. **Phone OTP Configuration**:
   - In **Authentication -> Providers -> Phone**, enable Phone sign-in and configure your SMS provider (e.g., Twilio / MessageBird / Vonage) for `+856` Laos and international numbers.
6. **Realtime**:
   - `0003_realtime_and_storage.sql` adds `messages`, `chat_groups`, `chat_members`, `posts`, `comments`, and `post_likes` to `supabase_realtime`.

## Environment Variables & Running

Pass Supabase credentials via `--dart-define` (never commit service-role keys into Flutter):

### Beta (default `lib/main.dart` or `lib/main_beta.dart`)

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

### Production (`lib/main_prod.dart`)

```bash
flutter build apk -t lib/main_prod.dart \
  --dart-define=SUPABASE_URL=https://YOUR_PROD_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_PROD_ANON_KEY
```

## Testing

```bash
flutter analyze
flutter test
```

> **Note (Beta account removal):** Permanent deletion of a Supabase Auth user requires a server-side Edge Function using the service-role key. In Beta, the Admin panel uses `admin_deactivate_user` to deactivate the account and remove all class/chat memberships safely.
