-- OMNIA, rede intranet (fase 2a), arquivo 02 de 04: funções do aparelho.
--
-- Rode depois do 01. No fim aparece a tabela "omnia_conferencia": todas as
-- linhas precisam ter ok = true.
--
-- O aparelho prova quem é com o token que ele mesmo gerou na primeira vez
-- que abriu o OMNIA. O banco guarda só o resumo (hash) do token.

-- A linha do aparelho, se o token confere; senão, uma linha vazia.
create or replace function omnia._aparelho(p_token text, p_rustdesk_id text)
returns omnia.aparelhos_registrados
language sql
stable
security definer
set search_path = ''
as $$
  select a.*
  from omnia.aparelhos_registrados a
  where a.rustdesk_id = p_rustdesk_id
    and p_token is not null
    and char_length(p_token) >= 32
    and a.token_hash = omnia._hash(p_token)
$$;
revoke all on function omnia._aparelho(text, text) from public, anon, authenticated;

-- O que o aparelho precisa saber: rede, quem usa e convites pendentes.
create or replace function omnia._estado(p_rustdesk_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d omnia.dispositivos;
  rd omnia.redes;
  m omnia.membros;
  convs jsonb;
begin
  select * into d from omnia.dispositivos where rustdesk_id = p_rustdesk_id;
  if d.id is not null then
    select * into rd from omnia.redes where id = d.rede_id;
    if d.membro_id is not null then
      select * into m from omnia.membros where id = d.membro_id;
    end if;
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', c.id,
           'rede_nome', r2.nome,
           'convidado_por', cp.nome,
           'usuario', cm.usuario,
           'compartilha_pastas', c.compartilha_pastas,
           'expira_em', c.expira_em)
         order by c.criado_em), '[]'::jsonb)
    into convs
  from omnia.convites c
  join omnia.redes r2 on r2.id = c.rede_id
  join omnia.membros cp on cp.id = c.criado_por
  left join omnia.membros cm on cm.id = c.membro_id
  where c.rustdesk_id_destino = p_rustdesk_id
    and c.situacao = 'pendente'
    and c.expira_em > now();

  return jsonb_build_object(
    'registrado', true,
    'rede', case when rd.id is null then null
                 else jsonb_build_object('id', rd.id, 'nome', rd.nome) end,
    'membro', case when m.id is null then null
                   else jsonb_build_object('usuario', m.usuario, 'nome', m.nome, 'nivel', m.nivel) end,
    'compartilha_pastas', coalesce(d.compartilha_pastas, false),
    'convites', convs);
end $$;
revoke all on function omnia._estado(text) from public, anon, authenticated;

-- Registra o aparelho. O primeiro que registrar um ID fica dono dele.
-- Devolve 'ok' ou 'ja_registrado'.
create or replace function public.omnia_registrar_aparelho(
  p_token text, p_rustdesk_id text, p_nome text, p_tipo text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v omnia.aparelhos_registrados;
  n integer;
begin
  if p_token is null or char_length(p_token) < 32 then
    raise exception 'token_invalido';
  end if;

  insert into omnia.aparelhos_registrados (rustdesk_id, token_hash, nome_original, tipo)
  values (p_rustdesk_id, omnia._hash(p_token), left(coalesce(p_nome, ''), 80), p_tipo)
  on conflict (rustdesk_id) do nothing;
  get diagnostics n = row_count;
  if n = 1 then
    return 'ok';
  end if;

  select * into v from omnia.aparelhos_registrados where rustdesk_id = p_rustdesk_id;
  if v.token_hash = omnia._hash(p_token) then
    update omnia.aparelhos_registrados
       set nome_original = left(coalesce(p_nome, ''), 80), tipo = p_tipo, visto_em = now()
     where rustdesk_id = p_rustdesk_id;
    return 'ok';
  end if;
  return 'ja_registrado';
end $$;
revoke all on function public.omnia_registrar_aparelho(text, text, text, text) from public;
grant execute on function public.omnia_registrar_aparelho(text, text, text, text) to anon, authenticated;

-- Estado do aparelho, chamado a cada 30 s com o app aberto.
create or replace function public.omnia_meu_estado(p_token text, p_rustdesk_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v omnia.aparelhos_registrados;
begin
  select * into v from omnia._aparelho(p_token, p_rustdesk_id);
  if v.rustdesk_id is null then
    return jsonb_build_object('registrado', false);
  end if;

  update omnia.aparelhos_registrados set visto_em = now() where rustdesk_id = p_rustdesk_id;
  update omnia.convites
     set situacao = 'expirado', decidido_em = now()
   where rustdesk_id_destino = p_rustdesk_id
     and situacao = 'pendente'
     and expira_em <= now();

  return omnia._estado(p_rustdesk_id);
end $$;
revoke all on function public.omnia_meu_estado(text, text) from public;
grant execute on function public.omnia_meu_estado(text, text) to anon, authenticated;

-- Aceita ou recusa um convite deste aparelho. Devolve o estado novo.
create or replace function public.omnia_responder_convite(
  p_token text, p_rustdesk_id text, p_convite_id uuid, p_aceitar boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v omnia.aparelhos_registrados;
  c omnia.convites;
  did uuid;
begin
  select * into v from omnia._aparelho(p_token, p_rustdesk_id);
  if v.rustdesk_id is null then
    raise exception 'aparelho_nao_registrado';
  end if;

  select * into c from omnia.convites where id = p_convite_id for update;
  if c.id is null or c.rustdesk_id_destino <> p_rustdesk_id or c.situacao <> 'pendente' then
    raise exception 'convite_invalido';
  end if;
  if c.expira_em <= now() then
    raise exception 'convite_expirado';
  end if;

  if not p_aceitar then
    update omnia.convites set situacao = 'recusado', decidido_em = now() where id = c.id;
    insert into omnia.eventos (rede_id, tipo) values (c.rede_id, 'recusou_convite');
    return omnia._estado(p_rustdesk_id);
  end if;

  if c.compartilha_pastas and exists (
       select 1 from omnia.dispositivos d
        where d.rede_id = c.rede_id
          and d.compartilha_pastas
          and d.rustdesk_id <> p_rustdesk_id) then
    raise exception 'pastas_em_outro';
  end if;

  insert into omnia.dispositivos (rede_id, rustdesk_id, membro_id, compartilha_pastas)
  values (c.rede_id, p_rustdesk_id, c.membro_id, c.compartilha_pastas)
  on conflict (rustdesk_id) do update
    set rede_id = excluded.rede_id,
        membro_id = excluded.membro_id,
        compartilha_pastas = excluded.compartilha_pastas
  returning id into did;

  update omnia.convites set situacao = 'aceito', decidido_em = now() where id = c.id;
  insert into omnia.eventos (rede_id, dispositivo_id, membro_id, tipo)
  values (c.rede_id, did, c.membro_id, 'entrou_na_rede');

  return omnia._estado(p_rustdesk_id);
end $$;
revoke all on function public.omnia_responder_convite(text, text, uuid, boolean) from public;
grant execute on function public.omnia_responder_convite(text, text, uuid, boolean) to anon, authenticated;

-- Conferência ---------------------------------------------------------------
create temp table if not exists omnia_conferencia (item text, ok boolean);
truncate omnia_conferencia;

do $$
declare
  r jsonb := '[]'::jsonb;
  t_a text := repeat('a', 43);
  t_b text := repeat('b', 43);
  t_c text := repeat('c', 43);
  v_master uuid := gen_random_uuid();
  v_user uuid := gen_random_uuid();
  v_rede uuid;
  v_conv1 uuid;
  v_conv2 uuid;
  v_conv_venc uuid;
  e jsonb;
  ok boolean;
begin
  begin
    -- Preparação: rede (a existente ou uma de teste), master e usuário.
    insert into auth.users (id, email, aud, role) values
      (v_master, 'conferencia-m-' || v_master || '@teste.invalid', 'authenticated', 'authenticated'),
      (v_user, 'conferencia-u-' || v_user || '@teste.invalid', 'authenticated', 'authenticated');
    select id into v_rede from omnia.redes limit 1;
    if v_rede is null then
      insert into omnia.redes (nome) values ('Rede de teste') returning id into v_rede;
    end if;
    insert into omnia.membros (id, rede_id, usuario, nome, nivel) values
      (v_master, v_rede, 'conf-master', 'Master de teste', 'master'),
      (v_user, v_rede, 'conf-usuario', 'Usuário de teste', 'usuario');

    r := r || jsonb_build_object('item', 'registrar novo = ok',
      'ok', public.omnia_registrar_aparelho(t_a, 'teste-a1', 'PC A', 'windows') = 'ok');
    r := r || jsonb_build_object('item', 'registrar de novo com o mesmo token = ok',
      'ok', public.omnia_registrar_aparelho(t_a, 'teste-a1', 'PC A', 'windows') = 'ok');
    r := r || jsonb_build_object('item', 'registrar com outro token = ja_registrado',
      'ok', public.omnia_registrar_aparelho(t_b, 'teste-a1', 'PC X', 'windows') = 'ja_registrado');

    begin
      perform public.omnia_registrar_aparelho('curto', 'teste-a9', 'PC', 'windows');
      r := r || jsonb_build_object('item', 'token curto = token_invalido', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'token curto = token_invalido', 'ok', sqlerrm = 'token_invalido');
    end;

    r := r || jsonb_build_object('item', 'meu_estado sem token válido = registrado false',
      'ok', (public.omnia_meu_estado(t_b, 'teste-a1') ->> 'registrado') = 'false');

    insert into omnia.convites (rede_id, rustdesk_id_destino, membro_id, criado_por)
    values (v_rede, 'teste-a1', v_user, v_master) returning id into v_conv1;
    e := public.omnia_meu_estado(t_a, 'teste-a1');
    r := r || jsonb_build_object('item', 'meu_estado lista o convite pendente',
      'ok', jsonb_array_length(e -> 'convites') = 1
            and (e -> 'convites' -> 0 ->> 'usuario') = 'conf-usuario'
            and (e -> 'convites' -> 0 ->> 'convidado_por') = 'Master de teste');

    perform public.omnia_registrar_aparelho(t_c, 'teste-a2', 'PC B', 'windows');
    insert into omnia.convites (rede_id, rustdesk_id_destino, criado_por, expira_em)
    values (v_rede, 'teste-a2', v_master, now() - interval '1 minute') returning id into v_conv_venc;
    e := public.omnia_meu_estado(t_c, 'teste-a2');
    r := r || jsonb_build_object('item', 'convite vencido sai da lista e vira expirado',
      'ok', jsonb_array_length(e -> 'convites') = 0
            and (select situacao from omnia.convites where id = v_conv_venc) = 'expirado');

    e := public.omnia_responder_convite(t_a, 'teste-a1', v_conv1, true);
    r := r || jsonb_build_object('item', 'aceitar liga o dispositivo ao membro e marca aceito',
      'ok', (e -> 'membro' ->> 'usuario') = 'conf-usuario'
            and (e -> 'rede' ->> 'id') = v_rede::text
            and (select situacao from omnia.convites where id = v_conv1) = 'aceito');

    insert into omnia.convites (rede_id, rustdesk_id_destino, criado_por, compartilha_pastas)
    values (v_rede, 'teste-a2', v_master, true) returning id into v_conv2;
    begin
      perform public.omnia_responder_convite(t_a, 'teste-a1', v_conv2, true);
      r := r || jsonb_build_object('item', 'aceitar convite de outro computador = convite_invalido', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'aceitar convite de outro computador = convite_invalido',
        'ok', sqlerrm = 'convite_invalido');
    end;

    if not exists (select 1 from omnia.dispositivos where rede_id = v_rede and compartilha_pastas) then
      update omnia.dispositivos set compartilha_pastas = true where rustdesk_id = 'teste-a1';
    end if;
    begin
      perform public.omnia_responder_convite(t_c, 'teste-a2', v_conv2, true);
      r := r || jsonb_build_object('item', 'aceitar com pastas quando outro já compartilha = pastas_em_outro', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'aceitar com pastas quando outro já compartilha = pastas_em_outro',
        'ok', sqlerrm = 'pastas_em_outro');
    end;

    perform public.omnia_responder_convite(t_c, 'teste-a2', v_conv2, false);
    r := r || jsonb_build_object('item', 'recusar marca recusado',
      'ok', (select situacao from omnia.convites where id = v_conv2) = 'recusado');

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
