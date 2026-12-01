-- OMNIA, rede intranet (fase 2a), arquivo 03 de 04: funções do master.
--
-- Rode depois do 02. No fim aparece a tabela "omnia_conferencia": todas as
-- linhas precisam ter ok = true.
--
-- Estas funções exigem o login do master (Supabase Auth). Quem não é master
-- ativo da rede recebe o erro "nao_autorizado".

-- O membro logado, se ele é master ativo; senão, erro.
create or replace function omnia._master()
returns omnia.membros
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  m omnia.membros;
begin
  select * into m from omnia.membros
   where id = auth.uid() and nivel = 'master' and ativo;
  if m.id is null then
    raise exception 'nao_autorizado';
  end if;
  return m;
end $$;
revoke all on function omnia._master() from public, anon, authenticated;

-- Tudo o que a tela "Pessoas e computadores" mostra.
create or replace function public.omnia_painel()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me omnia.membros;
  rd omnia.redes;
begin
  select * into me from omnia._master();
  select * into rd from omnia.redes where id = me.rede_id;
  return jsonb_build_object(
    'rede', jsonb_build_object('id', rd.id, 'nome', rd.nome),
    'eu', jsonb_build_object('id', me.id, 'usuario', me.usuario, 'nome', me.nome),
    'membros', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', m.id, 'usuario', m.usuario, 'nome', m.nome,
               'nivel', m.nivel, 'ativo', m.ativo) order by m.usuario)
        from omnia.membros m where m.rede_id = rd.id), '[]'::jsonb),
    'dispositivos', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', d.id, 'rustdesk_id', d.rustdesk_id, 'apelido', d.apelido,
               'nome_original', a.nome_original, 'tipo', a.tipo,
               'membro_id', d.membro_id, 'membro_usuario', m.usuario,
               'compartilha_pastas', d.compartilha_pastas, 'visto_em', a.visto_em)
             order by coalesce(nullif(d.apelido, ''), a.nome_original))
        from omnia.dispositivos d
        join omnia.aparelhos_registrados a on a.rustdesk_id = d.rustdesk_id
        left join omnia.membros m on m.id = d.membro_id
       where d.rede_id = rd.id), '[]'::jsonb),
    'convites', coalesce((
      select jsonb_agg(x.j order by x.criado_em desc)
        from (
          select c.criado_em,
                 jsonb_build_object(
                   'id', c.id, 'rustdesk_id_destino', c.rustdesk_id_destino,
                   'membro_id', c.membro_id, 'usuario', m.usuario,
                   'compartilha_pastas', c.compartilha_pastas,
                   'situacao', case when c.situacao = 'pendente' and c.expira_em <= now()
                                    then 'expirado' else c.situacao end,
                   'criado_em', c.criado_em, 'expira_em', c.expira_em,
                   'destino_registrado', exists (
                     select 1 from omnia.aparelhos_registrados a
                      where a.rustdesk_id = c.rustdesk_id_destino)) as j
            from omnia.convites c
            left join omnia.membros m on m.id = c.membro_id
           where c.rede_id = rd.id
             and (c.situacao = 'pendente'
                  or c.id in (select c2.id from omnia.convites c2
                               where c2.rede_id = rd.id and c2.situacao <> 'pendente'
                               order by c2.decidido_em desc nulls last
                               limit 20))
        ) x), '[]'::jsonb));
end $$;
revoke all on function public.omnia_painel() from public, anon;
grant execute on function public.omnia_painel() to authenticated;

-- Convida um computador da lista. p_membro_id vazio = sem pessoa.
create or replace function public.omnia_convidar(
  p_rustdesk_id text, p_membro_id uuid, p_compartilha boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me omnia.membros;
  mm omnia.membros;
  cid uuid;
begin
  select * into me from omnia._master();
  if p_rustdesk_id is null or p_rustdesk_id !~ '^[0-9A-Za-z_-]{3,32}$' then
    raise exception 'id_invalido';
  end if;
  if exists (select 1 from omnia.dispositivos
              where rustdesk_id = p_rustdesk_id and rede_id = me.rede_id) then
    raise exception 'ja_na_rede';
  end if;
  if exists (select 1 from omnia.convites
              where rede_id = me.rede_id and rustdesk_id_destino = p_rustdesk_id
                and situacao = 'pendente' and expira_em > now()) then
    raise exception 'convite_pendente';
  end if;
  -- Um pendente vencido ainda segura o índice único: vence ele antes.
  update omnia.convites set situacao = 'expirado', decidido_em = now()
   where rede_id = me.rede_id and rustdesk_id_destino = p_rustdesk_id
     and situacao = 'pendente' and expira_em <= now();

  if p_membro_id is not null then
    select * into mm from omnia.membros
     where id = p_membro_id and rede_id = me.rede_id and ativo;
    if mm.id is null then
      raise exception 'membro_invalido';
    end if;
  end if;
  if coalesce(p_compartilha, false) and exists (
       select 1 from omnia.dispositivos where rede_id = me.rede_id and compartilha_pastas) then
    raise exception 'pastas_em_outro';
  end if;

  insert into omnia.convites (rede_id, rustdesk_id_destino, membro_id, compartilha_pastas, criado_por)
  values (me.rede_id, p_rustdesk_id, p_membro_id, coalesce(p_compartilha, false), me.id)
  returning id into cid;
  insert into omnia.eventos (rede_id, membro_id, tipo) values (me.rede_id, me.id, 'convite_enviado');

  return jsonb_build_object(
    'id', cid,
    'destino_registrado', exists (select 1 from omnia.aparelhos_registrados
                                   where rustdesk_id = p_rustdesk_id));
end $$;
revoke all on function public.omnia_convidar(text, uuid, boolean) from public, anon;
grant execute on function public.omnia_convidar(text, uuid, boolean) to authenticated;

create or replace function public.omnia_cancelar_convite(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me omnia.membros;
begin
  select * into me from omnia._master();
  update omnia.convites set situacao = 'cancelado', decidido_em = now()
   where id = p_id and rede_id = me.rede_id and situacao = 'pendente';
  if not found then
    raise exception 'convite_invalido';
  end if;
end $$;
revoke all on function public.omnia_cancelar_convite(uuid) from public, anon;
grant execute on function public.omnia_cancelar_convite(uuid) to authenticated;

create or replace function public.omnia_renomear(p_dispositivo_id uuid, p_apelido text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me omnia.membros;
begin
  select * into me from omnia._master();
  update omnia.dispositivos set apelido = left(btrim(coalesce(p_apelido, '')), 40)
   where id = p_dispositivo_id and rede_id = me.rede_id;
  if not found then
    raise exception 'dispositivo_invalido';
  end if;
  insert into omnia.eventos (rede_id, dispositivo_id, membro_id, tipo)
  values (me.rede_id, p_dispositivo_id, me.id, 'renomeado');
end $$;
revoke all on function public.omnia_renomear(uuid, text) from public, anon;
grant execute on function public.omnia_renomear(uuid, text) to authenticated;

create or replace function public.omnia_editar_membro(p_membro_id uuid, p_nome text, p_nivel text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me omnia.membros;
begin
  select * into me from omnia._master();
  if p_membro_id = me.id and p_nivel <> 'master' then
    raise exception 'nao_pode_mudar_master';
  end if;
  update omnia.membros set nome = btrim(p_nome), nivel = p_nivel
   where id = p_membro_id and rede_id = me.rede_id;
  if not found then
    raise exception 'membro_invalido';
  end if;
  insert into omnia.eventos (rede_id, membro_id, tipo)
  values (me.rede_id, p_membro_id, 'permissoes_mudaram');
end $$;
revoke all on function public.omnia_editar_membro(uuid, text, text) from public, anon;
grant execute on function public.omnia_editar_membro(uuid, text, text) to authenticated;

-- Apaga o registro do ID (para um PC formatado registrar de novo). Tira o
-- computador da rede junto.
create or replace function public.omnia_liberar_id(p_rustdesk_id text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me omnia.membros;
begin
  select * into me from omnia._master();
  delete from omnia.aparelhos_registrados where rustdesk_id = p_rustdesk_id;
  if not found then
    raise exception 'aparelho_nao_registrado';
  end if;
  insert into omnia.eventos (rede_id, membro_id, tipo) values (me.rede_id, me.id, 'id_liberado');
end $$;
revoke all on function public.omnia_liberar_id(text) from public, anon;
grant execute on function public.omnia_liberar_id(text) to authenticated;

create or replace function public.omnia_remover_aparelho(p_dispositivo_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me omnia.membros;
begin
  select * into me from omnia._master();
  delete from omnia.dispositivos where id = p_dispositivo_id and rede_id = me.rede_id;
  if not found then
    raise exception 'dispositivo_invalido';
  end if;
  insert into omnia.eventos (rede_id, membro_id, tipo) values (me.rede_id, me.id, 'aparelho_removido');
end $$;
revoke all on function public.omnia_remover_aparelho(uuid) from public, anon;
grant execute on function public.omnia_remover_aparelho(uuid) to authenticated;

-- Conferência ---------------------------------------------------------------
create temp table if not exists omnia_conferencia (item text, ok boolean);
truncate omnia_conferencia;

do $$
declare
  r jsonb := '[]'::jsonb;
  v_master uuid := gen_random_uuid();
  v_user uuid := gen_random_uuid();
  v_rede uuid;
  v_disp uuid;
  v_conv uuid;
  p jsonb;
begin
  begin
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
    perform public.omnia_registrar_aparelho(repeat('a', 43), 'teste-b1', 'PC 1', 'windows');
    perform public.omnia_registrar_aparelho(repeat('b', 43), 'teste-b2', 'PC 2', 'windows');
    insert into omnia.dispositivos (rede_id, rustdesk_id, membro_id)
    values (v_rede, 'teste-b1', v_user) returning id into v_disp;

    perform set_config('request.jwt.claims', '{}', true);
    begin
      perform public.omnia_painel();
      r := r || jsonb_build_object('item', 'painel sem login = nao_autorizado', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'painel sem login = nao_autorizado', 'ok', sqlerrm = 'nao_autorizado');
    end;

    perform set_config('request.jwt.claims',
      json_build_object('sub', v_user, 'role', 'authenticated')::text, true);
    begin
      perform public.omnia_painel();
      r := r || jsonb_build_object('item', 'painel de usuário comum = nao_autorizado', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'painel de usuário comum = nao_autorizado', 'ok', sqlerrm = 'nao_autorizado');
    end;

    perform set_config('request.jwt.claims',
      json_build_object('sub', v_master, 'role', 'authenticated')::text, true);

    p := public.omnia_convidar('teste-b9', null, false);
    v_conv := (p ->> 'id')::uuid;
    r := r || jsonb_build_object('item', 'convidar destino não registrado = destino_registrado false',
      'ok', (p ->> 'destino_registrado') = 'false');

    begin
      perform public.omnia_convidar('teste-b9', null, false);
      r := r || jsonb_build_object('item', 'convidar de novo = convite_pendente', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'convidar de novo = convite_pendente', 'ok', sqlerrm = 'convite_pendente');
    end;

    begin
      perform public.omnia_convidar('teste-b1', v_user, false);
      r := r || jsonb_build_object('item', 'convidar quem já está na rede = ja_na_rede', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'convidar quem já está na rede = ja_na_rede', 'ok', sqlerrm = 'ja_na_rede');
    end;

    if not exists (select 1 from omnia.dispositivos where rede_id = v_rede and compartilha_pastas) then
      update omnia.dispositivos set compartilha_pastas = true where id = v_disp;
    end if;
    begin
      perform public.omnia_convidar('teste-b2', null, true);
      r := r || jsonb_build_object('item', 'convidar com pastas quando outro compartilha = pastas_em_outro', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'convidar com pastas quando outro compartilha = pastas_em_outro',
        'ok', sqlerrm = 'pastas_em_outro');
    end;

    p := public.omnia_painel();
    r := r || jsonb_build_object('item', 'painel do master traz membros, dispositivos e convites',
      'ok', jsonb_path_exists(p, '$.membros[*] ? (@.usuario == "conf-usuario")')
            and jsonb_path_exists(p, '$.dispositivos[*] ? (@.rustdesk_id == "teste-b1")')
            and jsonb_path_exists(p, '$.convites[*] ? (@.rustdesk_id_destino == "teste-b9")'));

    perform public.omnia_cancelar_convite(v_conv);
    r := r || jsonb_build_object('item', 'cancelar marca cancelado',
      'ok', (select situacao from omnia.convites where id = v_conv) = 'cancelado');

    perform public.omnia_renomear(v_disp, '  Servidor  ');
    r := r || jsonb_build_object('item', 'renomear grava o apelido aparado',
      'ok', (select apelido from omnia.dispositivos where id = v_disp) = 'Servidor');

    perform public.omnia_editar_membro(v_user, 'Nome novo', 'tecnico');
    begin
      perform public.omnia_editar_membro(v_master, 'Master', 'usuario');
      r := r || jsonb_build_object('item', 'editar_membro muda nome e nível; o próprio master = nao_pode_mudar_master', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'editar_membro muda nome e nível; o próprio master = nao_pode_mudar_master',
        'ok', sqlerrm = 'nao_pode_mudar_master'
              and (select nivel from omnia.membros where id = v_user) = 'tecnico'
              and (select nome from omnia.membros where id = v_user) = 'Nome novo');
    end;

    perform public.omnia_liberar_id('teste-b1');
    r := r || jsonb_build_object('item', 'liberar_id apaga registro e dispositivo',
      'ok', not exists (select 1 from omnia.aparelhos_registrados where rustdesk_id = 'teste-b1')
            and not exists (select 1 from omnia.dispositivos where id = v_disp));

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
