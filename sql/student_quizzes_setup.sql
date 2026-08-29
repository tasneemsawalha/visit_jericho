-- Student landmark quizzes, points, and leaderboard (Visit Jericho)
-- Run after supabase_setup.sql

alter table profiles add column if not exists student_points int not null default 0;
alter table profiles add column if not exists student_badges jsonb not null default '[]'::jsonb;

create table if not exists landmark_quizzes (
  id uuid primary key default gen_random_uuid(),
  landmark_id uuid not null references landmarks(id) on delete cascade unique,
  title_en text not null default 'Quick Quiz',
  title_ar text not null default 'اختبار سريع',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists quiz_questions (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references landmark_quizzes(id) on delete cascade,
  question_en text not null,
  question_ar text,
  option_a_en text not null,
  option_b_en text not null,
  option_c_en text not null,
  option_d_en text not null,
  option_a_ar text,
  option_b_ar text,
  option_c_ar text,
  option_d_ar text,
  correct_option text not null check (correct_option in ('a', 'b', 'c', 'd')),
  explanation_en text,
  explanation_ar text,
  points int not null default 10 check (points >= 0),
  sort_order int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists quiz_attempts (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references profiles(id) on delete cascade,
  question_id uuid not null references quiz_questions(id) on delete cascade,
  selected_option text not null check (selected_option in ('a', 'b', 'c', 'd')),
  is_correct boolean not null default false,
  points_earned int not null default 0 check (points_earned >= 0),
  attempted_at timestamptz not null default now(),
  unique (profile_id, question_id)
);

create index if not exists quiz_questions_quiz_idx on quiz_questions (quiz_id, sort_order);
create index if not exists quiz_attempts_profile_idx on quiz_attempts (profile_id, attempted_at desc);
create index if not exists profiles_student_points_idx on profiles (student_points desc)
  where role = 'student';

alter table landmark_quizzes enable row level security;
alter table quiz_questions enable row level security;
alter table quiz_attempts enable row level security;

-- Public read active quizzes/questions (answers validated server-side)
create policy "landmark_quizzes_public_select" on landmark_quizzes
  for select using (is_active = true);

create policy "quiz_questions_public_select" on quiz_questions
  for select using (
    is_active = true
    and exists (
      select 1 from landmark_quizzes q
      where q.id = quiz_questions.quiz_id and q.is_active = true
    )
  );

-- Sample quiz: Hisham Palace (admin can edit/add more)
insert into landmark_quizzes (landmark_id, title_en, title_ar, is_active)
select id, 'Hisham Palace Quiz', 'اختبار قصر هشام', true
from landmarks where slug = 'hisham-palace'
on conflict (landmark_id) do nothing;

insert into quiz_questions (
  quiz_id, question_en, question_ar,
  option_a_en, option_b_en, option_c_en, option_d_en,
  option_a_ar, option_b_ar, option_c_ar, option_d_ar,
  correct_option, explanation_en, explanation_ar, points, sort_order
)
select
  q.id,
  'In which historical period was Hisham Palace mainly built?',
  'في أي فترة تاريخية بُني قصر هشام بشكل رئيسي؟',
  'Umayyad period', 'Roman period', 'Ottoman period', 'Crusader period',
  'العصر الأموي', 'العصر الروماني', 'العصر العثماني', 'العصر الصليبي',
  'a',
  'Hisham Palace is a major early Islamic (Umayyad) site in Jericho.',
  'قصر هشام موقع إسلامي مبكر (أموي) مهم في أريحا.',
  10, 1
from landmark_quizzes q
join landmarks l on l.id = q.landmark_id
where l.slug = 'hisham-palace'
  and not exists (
    select 1 from quiz_questions qq where qq.quiz_id = q.id and qq.sort_order = 1
  );

insert into quiz_questions (
  quiz_id, question_en, question_ar,
  option_a_en, option_b_en, option_c_en, option_d_en,
  option_a_ar, option_b_ar, option_c_ar, option_d_ar,
  correct_option, explanation_en, explanation_ar, points, sort_order
)
select
  q.id,
  'What is Hisham Palace especially famous for?',
  'بماذا يشتهر قصر هشام بشكل خاص؟',
  'Mosaic floors and palace ruins', 'Pyramids', 'Modern museums', 'Roman amphitheater',
  'الفسيفساء وأطلال القصر', 'الأهرامات', 'متاحف حديثة', 'مدرج روماني',
  'a',
  'The site is renowned for Umayyad mosaics and palace remains.',
  'الموقع مشهور بفسيفساء أموية وأطلال القصر.',
  10, 2
from landmark_quizzes q
join landmarks l on l.id = q.landmark_id
where l.slug = 'hisham-palace'
  and not exists (
    select 1 from quiz_questions qq where qq.quiz_id = q.id and qq.sort_order = 2
  );

insert into quiz_questions (
  quiz_id, question_en, question_ar,
  option_a_en, option_b_en, option_c_en, option_d_en,
  option_a_ar, option_b_ar, option_c_ar, option_d_ar,
  correct_option, explanation_en, explanation_ar, points, sort_order
)
select
  q.id,
  'Hisham Palace is located near which city?',
  'يقع قصر هشام بالقرب من أي مدينة؟',
  'Jericho', 'Jerusalem', 'Ramallah', 'Nablus',
  'أريحا', 'القدس', 'رام الله', 'نابلس',
  'a',
  'The palace is one of Jericho''s key heritage landmarks.',
  'القصر من أهم معالم التراث في أريحا.',
  10, 3
from landmark_quizzes q
join landmarks l on l.id = q.landmark_id
where l.slug = 'hisham-palace'
  and not exists (
    select 1 from quiz_questions qq where qq.quiz_id = q.id and qq.sort_order = 3
  );
