-- 20261128_bridge_messages.sql
-- DRAFT. NOT APPLIED. UNTESTED against the live database. Additive only: no existing table, cron or function is changed.
-- Prerequisites: pg_net, pg_cron, supabase_vault (all installed on this project).
-- Vault secrets to create first (dashboard, never in chat): wake_router_url, wake_router_token.

create table if not exists ai_coordination.bridge_messages (
  id             uuid primary key default gen_random_uuid(),
  correlation_id uuid not null default gen_random_uuid(),
  from_agent     text not null check (length(from_agent) between 2 and 40),
  to_agent       text not null check (length(to_agent) between 2 and 40),
  msg_type       text not null check (msg_type in ('wake','task','report','alert','ack','reply')),
  priority       text not null default 'normal' check (priority in ('low','normal','high','critical')),
  subject        text not null check (length(subject) <= 200),
  body           jsonb not null default '{}'::jsonb,
  payload_hash   text,
  handshake_id   text,
  nonce          text not null,
  state          text not null default 'new' check (state in ('new','woken','acked','done','expired','escalated')),
  attempts       int  not null default 0,
  woke_at        timestamptz,
  acked_at       timestamptz,
  acked_by       text,
  created_at     timestamptz not null default now(),
  expires_at     timestamptz not null default now() + interval '6 hours',
  unique (from_agent, nonce)
);
create index if not exists bridge_inbox_idx on ai_coordination.bridge_messages (to_agent, state, created_at);

alter table ai_coordination.bridge_messages enable row level security;
revoke all on ai_coordination.bridge_messages from anon, authenticated;

-- Hash and secret guard (messages must never carry credentials)
create or replace function ai_coordination.bridge_before_insert() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.body::text ~* '(eyJ[A-Za-z0-9_-]{20,}|sb_secret_|service_role|app[ _-]?password|BEGIN [A-Z ]*PRIVATE KEY)' then
    raise exception 'bridge_message_contains_credential_pattern';
  end if;
  new.payload_hash := encode(sha256(convert_to(new.body::text, 'UTF8')), 'hex');
  return new;
end $$;
drop trigger if exists bridge_before_insert on ai_coordination.bridge_messages;
create trigger bridge_before_insert before insert on ai_coordination.bridge_messages
  for each row execute function ai_coordination.bridge_before_insert();

-- Push wake through pg_net to the wake-router Edge Function
create or replace function ai_coordination.bridge_wake(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare tok text; url text;
begin
  select decrypted_secret into tok from vault.decrypted_secrets where name = 'wake_router_token';
  select decrypted_secret into url from vault.decrypted_secrets where name = 'wake_router_url';
  if tok is null or url is null then return; end if;
  perform net.http_post(
    url := url,
    headers := jsonb_build_object('Content-Type','application/json','Authorization','Bearer '||tok),
    body := jsonb_build_object('message_id', p_id),
    timeout_milliseconds := 5000);
  update ai_coordination.bridge_messages
     set state = case when state = 'new' then 'woken' else state end,
         woke_at = now(), attempts = attempts + 1
   where id = p_id;
end $$;

create or replace function ai_coordination.bridge_after_insert() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform ai_coordination.bridge_wake(new.id);
  return new;
end $$;
drop trigger if exists bridge_after_insert on ai_coordination.bridge_messages;
create trigger bridge_after_insert after insert on ai_coordination.bridge_messages
  for each row execute function ai_coordination.bridge_after_insert();

-- Safe producers and acknowledgements (service role only)
create or replace function ai_coordination.send_bridge_message(
  p_from text, p_to text, p_type text, p_priority text, p_subject text, p_body jsonb,
  p_nonce text, p_handshake text default null, p_correlation uuid default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v uuid;
begin
  insert into ai_coordination.bridge_messages
    (from_agent,to_agent,msg_type,priority,subject,body,nonce,handshake_id,correlation_id)
  values (p_from,p_to,p_type,p_priority,p_subject,coalesce(p_body,'{}'::jsonb),p_nonce,p_handshake,
          coalesce(p_correlation, gen_random_uuid()))
  on conflict (from_agent, nonce) do nothing
  returning id into v;
  return v;
end $$;

create or replace function ai_coordination.ack_bridge_message(p_id uuid, p_by text) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  update ai_coordination.bridge_messages
     set state = 'acked', acked_at = now(), acked_by = p_by
   where id = p_id and to_agent = p_by and state in ('new','woken','escalated');
  return found;
end $$;

-- Safety net: re-wake, expire, escalate to a human alert
create or replace function ai_coordination.bridge_rewake() returns int
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  update ai_coordination.bridge_messages set state = 'expired'
   where state in ('new','woken') and expires_at < now();
  for r in select id from ai_coordination.bridge_messages
            where state in ('new','woken') and attempts < 5
              and coalesce(woke_at, created_at) < now() - interval '2 minutes'
            order by created_at limit 20 loop
    perform ai_coordination.bridge_wake(r.id); n := n + 1;
  end loop;
  with esc as (
    update ai_coordination.bridge_messages set state = 'escalated'
     where state in ('new','woken') and attempts >= 5
     returning id, to_agent, subject)
  insert into ai_coordination.bridge_messages
    (from_agent,to_agent,msg_type,priority,subject,body,nonce,correlation_id)
  select 'system','david','alert','high','Unacknowledged: '||left(subject,120),
         jsonb_build_object('original_id', id, 'to', to_agent), 'escalate:'||id, id from esc
  on conflict (from_agent, nonce) do nothing;
  return n;
end $$;

revoke all on function ai_coordination.bridge_wake(uuid) from public, anon, authenticated;
revoke all on function ai_coordination.send_bridge_message(text,text,text,text,text,jsonb,text,text,uuid) from public, anon, authenticated;
revoke all on function ai_coordination.ack_bridge_message(uuid,text) from public, anon, authenticated;
revoke all on function ai_coordination.bridge_rewake() from public, anon, authenticated;

-- Schedule (offset minutes so it never collides with the existing */5 jobs)
select cron.schedule('bridge-rewake', '2-57/5 * * * *', $$select ai_coordination.bridge_rewake()$$);

-- ROLLBACK
-- select cron.unschedule('bridge-rewake');
-- drop table ai_coordination.bridge_messages cascade;
-- drop function ai_coordination.bridge_rewake(), ai_coordination.bridge_wake(uuid), ai_coordination.bridge_after_insert(),
--   ai_coordination.bridge_before_insert(), ai_coordination.ack_bridge_message(uuid,text),
--   ai_coordination.send_bridge_message(text,text,text,text,text,jsonb,text,text,uuid);
