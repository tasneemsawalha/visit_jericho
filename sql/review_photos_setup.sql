-- Review photos for visitor uploads
-- Run in Supabase SQL editor

alter table public.reviews
  add column if not exists photo_urls text[] not null default '{}';

create index if not exists reviews_photo_urls_idx
  on public.reviews using gin (photo_urls);
