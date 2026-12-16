-- Environnement minimal « comme Supabase » pour restaurer une sauvegarde hors de Supabase et la vérifier
-- (rôles, schéma auth avec ses fonctions, extensions). Sert uniquement au test de restauration.
do $$ begin create role anon nologin; exception when duplicate_object then null; end $$;
do $$ begin create role authenticated nologin; exception when duplicate_object then null; end $$;
do $$ begin create role service_role nologin; exception when duplicate_object then null; end $$;
do $$ begin create role supabase_admin nologin; exception when duplicate_object then null; end $$;
create schema if not exists auth;
create schema if not exists extensions;
create schema if not exists storage;
create extension if not exists pgcrypto with schema extensions;
create extension if not exists pg_trgm with schema extensions;
create extension if not exists "uuid-ossp" with schema extensions;
create extension if not exists unaccent with schema extensions;
create or replace function auth.jwt() returns jsonb language sql stable as $$ select null::jsonb $$;
create or replace function auth.uid() returns uuid language sql stable as $$ select null::uuid $$;
create or replace function auth.role() returns text language sql stable as $$ select null::text $$;
create or replace function auth.email() returns text language sql stable as $$ select null::text $$;
create table if not exists auth.users (id uuid primary key, email text);
create table if not exists storage.buckets (id text primary key, name text, public boolean);
create table if not exists storage.objects (id uuid primary key default gen_random_uuid(), bucket_id text, name text);
-- le dump recrée le schéma public
drop schema if exists public cascade;
