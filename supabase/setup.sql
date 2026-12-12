-- MISTÉRIO PRIVÊ — base inicial do banco e políticas RLS
-- Execute uma única vez no SQL Editor de um projeto Supabase NOVO.
-- Não habilita pagamentos nem armazenamento de mídia: esses fornecedores serão definidos depois.

begin;

create schema if not exists private;
revoke all on schema private from public;
revoke all on schema private from anon, authenticated;
grant usage on schema private to authenticated;\ngrant usage on schema public to authenticated;\ngrant usage on schema public to anon;

create type public.mp_role as enum ('owner', 'admin', 'editor', 'moderator');
create type public.mp_age_status as enum ('pending', 'verified', 'rejected');
create type public.mp_media_kind as enum ('photo', 'video');
create type public.mp_access_level as enum ('free', 'vip');
create type public.mp_content_status as enum ('draft', 'published', 'removed');
create type public.mp_subscription_status as enum ('pending', 'active', 'past_due', 'cancelled', 'expired');

create table public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  age_attested_at timestamptz,
  age_verification_status public.mp_age_status not null default 'pending',
  age_verified_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint mp_profile_verified_timestamp check (
    (age_verification_status = 'verified' and age_verified_at is not null)
    or (age_verification_status <> 'verified' and age_verified_at is null)
  )
);

create table public.user_roles (
  user_id uuid not null references auth.users(id) on delete cascade,
  role public.mp_role not null,
  granted_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (user_id, role)
);
create unique index mp_single_owner_only on public.user_roles(role) where role = 'owner';

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  slug text not null unique,
  description text,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.content_items (
  id uuid primary key default gen_random_uuid(),
  category_id uuid references public.categories(id) on delete set null,
  title text not null,
  slug text not null unique,
  description text,
  media_kind public.mp_media_kind not null,
  access_level public.mp_access_level not null default 'free',
  status public.mp_content_status not null default 'draft',
  cover_object_path text,
  media_object_path text,
  published_at timestamptz,
  created_by uuid references auth.users(id) on delete set null,
  updated_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint mp_published_has_date check (status <> 'published' or published_at is not null)
);

create table public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  plan_code text not null,
  status public.mp_subscription_status not null default 'pending',
  provider_name text,
  provider_reference text unique,
  current_period_start timestamptz,
  current_period_end timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint mp_subscription_period check (
    current_period_end is null or current_period_start is null or current_period_end > current_period_start
  )
);
create index mp_subscriptions_user_status on public.subscriptions(user_id, status);

create table public.content_rights (
  id uuid primary key default gen_random_uuid(),
  content_id uuid not null references public.content_items(id) on delete cascade,
  consent_confirmed boolean not null default false,
  rights_confirmed boolean not null default false,
  evidence_reference text,
  review_notes text,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint mp_rights_must_be_confirmed check (
    (reviewed_at is null) or (consent_confirmed = true and rights_confirmed = true)
  )
);

create table public.audit_logs (
  id bigint generated always as identity primary key,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null,
  entity_name text not null,
  record_id uuid,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index mp_audit_logs_created_at on public.audit_logs(created_at desc);
create index mp_audit_logs_actor on public.audit_logs(actor_id, created_at desc);

-- Funções privadas usadas pelas políticas. Nenhuma autorização depende de user_metadata.
create or replace function private.has_any_role(_allowed public.mp_role[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.user_roles r
    where r.user_id = (select auth.uid())
      and r.role = any (_allowed)
  );
$$;

create or replace function private.is_age_verified()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    where p.user_id = (select auth.uid())
      and p.age_verification_status = 'verified'
      and p.age_verified_at is not null
  );
$$;

create or replace function private.has_active_vip()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.subscriptions s
    where s.user_id = (select auth.uid())
      and s.status = 'active'
      and (s.current_period_end is null or s.current_period_end > now())
      and (s.current_period_start is null or s.current_period_start <= now())
  );
$$;

create or replace function private.can_manage_content()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.has_any_role(array['owner', 'admin', 'editor']::public.mp_role[]);
$$;

revoke all on function private.has_any_role(public.mp_role[]) from public, anon;
revoke all on function private.is_age_verified() from public, anon;
revoke all on function private.has_active_vip() from public, anon;
revoke all on function private.can_manage_content() from public, anon;
grant execute on function private.has_any_role(public.mp_role[]) to authenticated;
grant execute on function private.is_age_verified() to authenticated;
grant execute on function private.has_active_vip() to authenticated;
grant execute on function private.can_manage_content() to authenticated;

-- Cria o perfil automaticamente no cadastro. A declaração de idade não equivale a verificação.
create or replace function private.create_profile_for_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (user_id, display_name, age_attested_at)
  values (
    new.id,
    nullif(trim(coalesce(new.raw_user_meta_data ->> 'display_name', '')), ''),
    case
      when coalesce(new.raw_user_meta_data ->> 'age_attested', 'false') = 'true' then now()
      else null
    end
  )
  on conflict (user_id) do nothing;
  return new;
end;
$$;
revoke all on function private.create_profile_for_auth_user() from public, anon, authenticated;

create trigger mp_on_auth_user_created
  after insert on auth.users
  for each row execute function private.create_profile_for_auth_user();

create or replace function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;
revoke all on function private.set_updated_at() from public, anon, authenticated;

create trigger mp_profiles_updated_at before update on public.profiles
  for each row execute function private.set_updated_at();
create trigger mp_categories_updated_at before update on public.categories
  for each row execute function private.set_updated_at();
create trigger mp_content_updated_at before update on public.content_items
  for each row execute function private.set_updated_at();
create trigger mp_subscriptions_updated_at before update on public.subscriptions
  for each row execute function private.set_updated_at();
create trigger mp_rights_updated_at before update on public.content_rights
  for each row execute function private.set_updated_at();

-- Auditoria append-only para alterações administrativas e de conteúdo.
create or replace function private.capture_audit_log()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row jsonb;
  v_record_id uuid;
begin
  if tg_op = 'DELETE' then
    v_row := to_jsonb(old);
  else
    v_row := to_jsonb(new);
  end if;

  v_record_id := coalesce(
    nullif(v_row ->> 'id', '')::uuid,
    nullif(v_row ->> 'user_id', '')::uuid
  );

  insert into public.audit_logs (actor_id, action, entity_name, record_id, details)
  values (
    (select auth.uid()),
    tg_op,
    tg_table_name,
    v_record_id,
    jsonb_build_object('operation', tg_op)
  );

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;
revoke all on function private.capture_audit_log() from public, anon, authenticated;

-- Impede publicação sem registro administrativo de consentimento e direitos.
create or replace function private.require_rights_before_publish()
returns trigger
language plpgsql
set search_path = ''
as $
begin
  if new.status = 'published' and not exists (
    select 1
    from public.content_rights cr
    where cr.content_id = new.id
      and cr.consent_confirmed = true
      and cr.rights_confirmed = true
      and cr.reviewed_at is not null
  ) then
    raise exception 'Conteúdo não pode ser publicado sem consentimento e direitos de uso revisados.';
  end if;
  return new;
end;
$;
revoke all on function private.require_rights_before_publish() from public, anon, authenticated;

create trigger mp_require_rights_before_publish
  before insert or update of status on public.content_items
  for each row execute function private.require_rights_before_publish();

create trigger mp_audit_content after insert or update or delete on public.content_items
  for each row execute function private.capture_audit_log();
create trigger mp_audit_roles after insert or update or delete on public.user_roles
  for each row execute function private.capture_audit_log();
create trigger mp_audit_subscriptions after insert or update or delete on public.subscriptions
  for each row execute function private.capture_audit_log();
create trigger mp_audit_rights after insert or update or delete on public.content_rights
  for each row execute function private.capture_audit_log();

-- RLS obrigatório: nenhuma tabela pública fica acessível sem uma política explícita.
alter table public.profiles enable row level security;
alter table public.user_roles enable row level security;
alter table public.categories enable row level security;
alter table public.content_items enable row level security;
alter table public.subscriptions enable row level security;
alter table public.content_rights enable row level security;
alter table public.audit_logs enable row level security;

grant select on public.profiles to authenticated;
grant update (display_name) on public.profiles to authenticated;
grant select, insert, update, delete on public.user_roles to authenticated;
grant select, insert, update, delete on public.categories to authenticated;
grant select, insert, update, delete on public.content_items to authenticated;
grant select, insert, update, delete on public.subscriptions to authenticated;
grant select, insert, update, delete on public.content_rights to authenticated;
grant select on public.audit_logs to authenticated;
grant usage, select on all sequences in schema public to authenticated;

create policy "mp_profiles_read_self_or_staff"
on public.profiles for select to authenticated
using (
  user_id = (select auth.uid())
  or private.has_any_role(array['owner', 'admin', 'moderator']::public.mp_role[])
);

create policy "mp_profiles_update_own_display_name"
on public.profiles for update to authenticated
using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));

create policy "mp_roles_read_self_or_admin"
on public.user_roles for select to authenticated
using (
  user_id = (select auth.uid())
  or private.has_any_role(array['owner', 'admin']::public.mp_role[])
);

create policy "mp_roles_insert_owner_only"
on public.user_roles for insert to authenticated
with check (private.has_any_role(array['owner']::public.mp_role[]));

create policy "mp_roles_update_owner_only"
on public.user_roles for update to authenticated
using (private.has_any_role(array['owner']::public.mp_role[]))
with check (private.has_any_role(array['owner']::public.mp_role[]));

create policy "mp_roles_delete_owner_only"
on public.user_roles for delete to authenticated
using (private.has_any_role(array['owner']::public.mp_role[]));

create policy "mp_categories_read_verified_or_content_staff"
on public.categories for select to authenticated
using (
  (is_active = true and private.is_age_verified())
  or private.can_manage_content()
);

create policy "mp_categories_manage_content_staff"
on public.categories for all to authenticated
using (private.can_manage_content())
with check (private.can_manage_content());

create policy "mp_content_read_authorized_adults"
on public.content_items for select to authenticated
using (
  private.can_manage_content()
  or (
    status = 'published'
    and published_at is not null
    and published_at <= now()
    and private.is_age_verified()
    and (
      access_level = 'free'
      or private.has_active_vip()
    )
  )
);

create policy "mp_content_manage_content_staff"
on public.content_items for all to authenticated
using (private.can_manage_content())
with check (private.can_manage_content());

create policy "mp_subscriptions_read_self_or_admin"
on public.subscriptions for select to authenticated
using (
  user_id = (select auth.uid())
  or private.has_any_role(array['owner', 'admin']::public.mp_role[])
);

create policy "mp_subscriptions_manage_admin"
on public.subscriptions for all to authenticated
using (private.has_any_role(array['owner', 'admin']::public.mp_role[]))
with check (private.has_any_role(array['owner', 'admin']::public.mp_role[]));

create policy "mp_rights_read_content_staff"
on public.content_rights for select to authenticated
using (private.can_manage_content());

create policy "mp_rights_insert_admin_editor"
on public.content_rights for insert to authenticated
with check (private.can_manage_content());

create policy "mp_rights_update_admin_editor"
on public.content_rights for update to authenticated
using (private.can_manage_content())
with check (private.can_manage_content());

create policy "mp_rights_delete_admin"
on public.content_rights for delete to authenticated
using (private.has_any_role(array['owner', 'admin']::public.mp_role[]));

create policy "mp_audit_read_admin_only"
on public.audit_logs for select to authenticated
using (private.has_any_role(array['owner', 'admin']::public.mp_role[]));

commit;
