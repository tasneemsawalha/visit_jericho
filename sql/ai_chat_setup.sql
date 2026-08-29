-- AI chat persistence for Visit Jericho (SambaNova assistant)
-- Run after supabase_setup.sql

create table if not exists ai_chat_sessions (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid references profiles(id) on delete cascade not null,
  title text default 'New chat',
  role_context text default 'visitor',
  locale text default 'en',
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table if not exists ai_chat_messages (
  id uuid primary key default gen_random_uuid(),
  session_id uuid references ai_chat_sessions(id) on delete cascade not null,
  role text not null check (role in ('user', 'assistant', 'system')),
  content text not null,
  created_at timestamptz default now()
);

create index if not exists ai_chat_sessions_profile_idx
  on ai_chat_sessions(profile_id, updated_at desc);

create index if not exists ai_chat_messages_session_idx
  on ai_chat_messages(session_id, created_at asc);

alter table ai_chat_sessions enable row level security;
alter table ai_chat_messages enable row level security;

create policy "ai_chat_sessions_select_own" on ai_chat_sessions
  for select using (profile_id in (
    select id from profiles where auth_uid = auth.uid()
  ));

create policy "ai_chat_messages_select_own" on ai_chat_messages
  for select using (session_id in (
    select s.id from ai_chat_sessions s
    join profiles p on p.id = s.profile_id
    where p.auth_uid = auth.uid()
  ));
