-- OMNIA, rede intranet (fase 2a), arquivo 01 de 04: esquema.
--
-- Cole este arquivo inteiro no SQL Editor do Supabase e clique em Run.
-- No fim aparece a tabela "omnia_conferencia": todas as linhas precisam
-- ter ok = true. A conferência testa e desfaz tudo; não fica dado de teste.
--
-- As tabelas ficam no esquema privado "omnia", com RLS ligada e sem
-- políticas: ninguém lê nem escreve direto pela API. Tudo passa pelas
-- funções dos arquivos 02 a 04.

create extension if not exists pgcrypto with schema extensions;

create schema if not exists omnia;
revoke all on schema omnia from public, anon, authenticated;

create table if not exists omnia.redes (
  id uuid primary key default gen_random_uuid(),
  nome text not null check (char_length(btrim(nome)) between 2 and 40),
  criada_em timestamptz not null default now()
);
-- Uma rede só por projeto.
create unique index if not exists redes_uma_so on omnia.redes ((true));

create table if not exists omnia.membros (
  id uuid primary key references auth.users (id) on delete cascade,
  rede_id uuid not null references omnia.redes (id) on delete cascade,
  usuario text not null check (usuario ~ '^[a-z0-9._-]{3,32}$'),
  nome text not null check (char_length(btrim(nome)) between 1 and 60),
  nivel text not null check (nivel in ('master', 'tecnico', 'usuario')),
  permissoes jsonb not null default '{}'::jsonb,
  ativo boolean not null default true,
  criado_em timestamptz not null default now(),
  unique (rede_id, usuario)
);

create table if not exists omnia.aparelhos_registrados (
  rustdesk_id text primary key check (rustdesk_id ~ '^[0-9A-Za-z_-]{3,32}$'),
  token_hash text not null,
  nome_original text not null default '',
  tipo text not null check (tipo in ('windows', 'android')),
  registrado_em timestamptz not null default now(),
  visto_em timestamptz not null default now()
);

create table if not exists omnia.dispositivos (
  id uuid primary key default gen_random_uuid(),
  rede_id uuid not null references omnia.redes (id) on delete cascade,
  rustdesk_id text not null unique
    references omnia.aparelhos_registrados (rustdesk_id) on delete cascade,
  apelido text not null default '',
  membro_id uuid references omnia.membros (id) on delete set null,
  compartilha_pastas boolean not null default false,
  criado_em timestamptz not null default now()
);
-- Só um computador compartilha as pastas da rede.
create unique index if not exists dispositivos_um_servidor
  on omnia.dispositivos (rede_id) where compartilha_pastas;

create table if not exists omnia.convites (
  id uuid primary key default gen_random_uuid(),
  rede_id uuid not null references omnia.redes (id) on delete cascade,
  rustdesk_id_destino text not null,
  membro_id uuid references omnia.membros (id) on delete cascade,
  compartilha_pastas boolean not null default false,
  criado_por uuid not null references omnia.membros (id) on delete cascade,
  criado_em timestamptz not null default now(),
  expira_em timestamptz not null default now() + interval '7 days',
  situacao text not null default 'pendente'
    check (situacao in ('pendente', 'aceito', 'recusado', 'cancelado', 'expirado')),
  decidido_em timestamptz
);
-- Só um convite esperando resposta por computador.
create unique index if not exists convites_um_pendente
  on omnia.convites (rede_id, rustdesk_id_destino) where situacao = 'pendente';
create index if not exists convites_destino on omnia.convites (rustdesk_id_destino);

create table if not exists omnia.eventos (
  id bigserial primary key,
  rede_id uuid not null references omnia.redes (id) on delete cascade,
  dispositivo_id uuid references omnia.dispositivos (id) on delete set null,
  membro_id uuid references omnia.membros (id) on delete set null,
  tipo text not null,
  em timestamptz not null default now()
);
create index if not exists eventos_rede_em on omnia.eventos (rede_id, em desc);

alter table omnia.redes enable row level security;
alter table omnia.membros enable row level security;
alter table omnia.aparelhos_registrados enable row level security;
alter table omnia.dispositivos enable row level security;
alter table omnia.convites enable row level security;
alter table omnia.eventos enable row level security;

-- Resumo (sha256 em hexadecimal) do token do aparelho.
create or replace function omnia._hash(t text)
returns text
language sql
immutable
set search_path = ''
as $$
  select encode(extensions.digest(t, 'sha256'), 'hex')
$$;
revoke all on function omnia._hash(text) from public, anon, authenticated;

-- Conferência ---------------------------------------------------------------
create temp table if not exists omnia_conferencia (item text, ok boolean);
truncate omnia_conferencia;

do $$
declare
  r jsonb := '[]'::jsonb;
  v_uid uuid := gen_random_uuid();
  v_rede uuid;
begin
  begin
    insert into auth.users (id, email, aud, role)
    values (v_uid, 'conferencia-' || v_uid || '@teste.invalid', 'authenticated', 'authenticated');

    select id into v_rede from omnia.redes limit 1;
    if v_rede is null then
      insert into omnia.redes (nome) values ('Rede de teste') returning id into v_rede;
    end if;

    begin
      insert into omnia.redes (nome) values ('Segunda rede');
      r := r || jsonb_build_object('item', 'segunda rede recusada pelo índice único', 'ok', false);
    exception when unique_violation then
      r := r || jsonb_build_object('item', 'segunda rede recusada pelo índice único', 'ok', true);
    end;

    begin
      insert into omnia.membros (id, rede_id, usuario, nome, nivel)
      values (v_uid, v_rede, 'Ana Maria', 'Ana', 'usuario');
      r := r || jsonb_build_object('item', 'usuario com espaço e maiúscula recusado', 'ok', false);
    exception when check_violation then
      r := r || jsonb_build_object('item', 'usuario com espaço e maiúscula recusado', 'ok', true);
    end;

    r := r || jsonb_build_object('item', 'resumo sha256 do token confere',
      'ok', omnia._hash('abc') = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');

    raise exception 'desfazer';
  exception when others then
    if sqlerrm <> 'desfazer' then
      r := r || jsonb_build_object('item', 'erro inesperado: ' || sqlerrm, 'ok', false);
    end if;
  end;
  insert into omnia_conferencia
  select x ->> 'item', (x ->> 'ok')::boolean from jsonb_array_elements(r) x;
end $$;

select * from omnia_conferencia;
