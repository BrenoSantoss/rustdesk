-- OMNIA, rede intranet (fase 2a), arquivo 04 de 04: funções do serviço.
--
-- Rode depois do 03. No fim aparece a tabela "omnia_conferencia": todas as
-- linhas precisam ter ok = true.
--
-- Só a função "omnia-admin" (Edge Function, com a chave de serviço) chama
-- estas funções. Elas cuidam do que precisa de um usuário novo no Auth:
-- criar a rede com o master e criar ou desativar usuários.

create or replace function omnia._permissoes_padrao(p_nivel text)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case p_nivel
    when 'master' then '{"pastas": true, "ver_computadores": true, "acessar_computadores": true, "desconectar": true, "sair_da_conta": true, "configuracoes": true}'::jsonb
    when 'tecnico' then '{"pastas": true, "ver_computadores": true, "acessar_computadores": true, "desconectar": false, "sair_da_conta": true, "configuracoes": false}'::jsonb
    else '{"pastas": true, "ver_computadores": false, "acessar_computadores": false, "desconectar": false, "sair_da_conta": false, "configuracoes": false}'::jsonb
  end
$$;
revoke all on function omnia._permissoes_padrao(text) from public, anon, authenticated;

-- A rede do master, ou erro.
create or replace function omnia._rede_do_master(p_master uuid)
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v uuid;
begin
  select rede_id into v from omnia.membros
   where id = p_master and nivel = 'master' and ativo;
  if v is null then
    raise exception 'nao_autorizado';
  end if;
  return v;
end $$;
revoke all on function omnia._rede_do_master(uuid) from public, anon, authenticated;

create or replace function public.omnia_srv_criar_rede(
  p_rede_id uuid, p_user_id uuid, p_token text, p_rustdesk_id text,
  p_nome_rede text, p_usuario text, p_nome text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v omnia.aparelhos_registrados;
  did uuid;
begin
  if exists (select 1 from omnia.redes) then
    raise exception 'rede_ja_existe';
  end if;
  select * into v from omnia._aparelho(p_token, p_rustdesk_id);
  if v.rustdesk_id is null then
    raise exception 'aparelho_nao_registrado';
  end if;

  begin
    insert into omnia.redes (id, nome) values (p_rede_id, btrim(p_nome_rede));
  exception when unique_violation then
    raise exception 'rede_ja_existe';
  end;
  insert into omnia.membros (id, rede_id, usuario, nome, nivel, permissoes)
  values (p_user_id, p_rede_id, p_usuario, btrim(p_nome), 'master', omnia._permissoes_padrao('master'));
  insert into omnia.dispositivos (rede_id, rustdesk_id, membro_id)
  values (p_rede_id, p_rustdesk_id, p_user_id)
  on conflict (rustdesk_id) do update set rede_id = excluded.rede_id, membro_id = excluded.membro_id
  returning id into did;
  insert into omnia.eventos (rede_id, dispositivo_id, membro_id, tipo)
  values (p_rede_id, did, p_user_id, 'rede_criada');

  return jsonb_build_object('rede_id', p_rede_id);
end $$;
revoke all on function public.omnia_srv_criar_rede(uuid, uuid, text, text, text, text, text) from public, anon, authenticated;
grant execute on function public.omnia_srv_criar_rede(uuid, uuid, text, text, text, text, text) to service_role;

create or replace function public.omnia_srv_master_de(p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  return jsonb_build_object('rede_id', omnia._rede_do_master(p_user_id));
end $$;
revoke all on function public.omnia_srv_master_de(uuid) from public, anon, authenticated;
grant execute on function public.omnia_srv_master_de(uuid) to service_role;

create or replace function public.omnia_srv_criar_membro(
  p_master uuid, p_user_id uuid, p_usuario text, p_nome text, p_nivel text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rede uuid := omnia._rede_do_master(p_master);
begin
  if exists (select 1 from omnia.membros where rede_id = v_rede and usuario = p_usuario) then
    raise exception 'usuario_existe';
  end if;
  insert into omnia.membros (id, rede_id, usuario, nome, nivel, permissoes)
  values (p_user_id, v_rede, p_usuario, btrim(p_nome), p_nivel, omnia._permissoes_padrao(p_nivel));
  insert into omnia.eventos (rede_id, membro_id, tipo) values (v_rede, p_user_id, 'membro_criado');
  return jsonb_build_object('id', p_user_id);
end $$;
revoke all on function public.omnia_srv_criar_membro(uuid, uuid, text, text, text) from public, anon, authenticated;
grant execute on function public.omnia_srv_criar_membro(uuid, uuid, text, text, text) to service_role;

create or replace function public.omnia_srv_membro(p_master uuid, p_membro_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rede uuid := omnia._rede_do_master(p_master);
  m omnia.membros;
begin
  select * into m from omnia.membros where id = p_membro_id and rede_id = v_rede;
  if m.id is null then
    raise exception 'membro_invalido';
  end if;
  return jsonb_build_object('id', m.id, 'usuario', m.usuario);
end $$;
revoke all on function public.omnia_srv_membro(uuid, uuid) from public, anon, authenticated;
grant execute on function public.omnia_srv_membro(uuid, uuid) to service_role;

create or replace function public.omnia_srv_desativar_membro(p_master uuid, p_membro_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rede uuid := omnia._rede_do_master(p_master);
begin
  if p_membro_id = p_master then
    raise exception 'nao_pode_desativar_master';
  end if;
  update omnia.membros set ativo = false where id = p_membro_id and rede_id = v_rede;
  if not found then
    raise exception 'membro_invalido';
  end if;
  insert into omnia.eventos (rede_id, membro_id, tipo) values (v_rede, p_membro_id, 'membro_desativado');
end $$;
revoke all on function public.omnia_srv_desativar_membro(uuid, uuid) from public, anon, authenticated;
grant execute on function public.omnia_srv_desativar_membro(uuid, uuid) to service_role;

-- Conferência ---------------------------------------------------------------
create temp table if not exists omnia_conferencia (item text, ok boolean);
truncate omnia_conferencia;

do $$
declare
  r jsonb := '[]'::jsonb;
  v_master uuid := gen_random_uuid();
  v_user uuid := gen_random_uuid();
  v_rede uuid := gen_random_uuid();
  t text := repeat('c', 43);
begin
  begin
    insert into auth.users (id, email, aud, role) values
      (v_master, 'conferencia-m-' || v_master || '@teste.invalid', 'authenticated', 'authenticated'),
      (v_user, 'conferencia-u-' || v_user || '@teste.invalid', 'authenticated', 'authenticated');

    if not exists (select 1 from omnia.redes) then
      begin
        perform public.omnia_srv_criar_rede(v_rede, v_master, t, 'teste-c1', 'Rede de teste', 'conf-master', 'Master de teste');
        r := r || jsonb_build_object('item', 'criar_rede com aparelho não registrado = aparelho_nao_registrado', 'ok', false);
      exception when others then
        r := r || jsonb_build_object('item', 'criar_rede com aparelho não registrado = aparelho_nao_registrado',
          'ok', sqlerrm = 'aparelho_nao_registrado');
      end;

      perform public.omnia_registrar_aparelho(t, 'teste-c1', 'PC do master', 'windows');
      perform public.omnia_srv_criar_rede(v_rede, v_master, t, 'teste-c1', 'Rede de teste', 'conf-master', 'Master de teste');
      r := r || jsonb_build_object('item', 'criar_rede cria rede, master e dispositivo',
        'ok', exists (select 1 from omnia.redes where id = v_rede)
              and exists (select 1 from omnia.membros where id = v_master and nivel = 'master'
                            and (permissoes ->> 'configuracoes')::boolean)
              and exists (select 1 from omnia.dispositivos where rustdesk_id = 'teste-c1' and membro_id = v_master));
    else
      select id into v_rede from omnia.redes limit 1;
      insert into omnia.membros (id, rede_id, usuario, nome, nivel)
      values (v_master, v_rede, 'conf-master', 'Master de teste', 'master');
      r := r || jsonb_build_object('item', 'criar_rede: a rede já existe, teste de criação pulado', 'ok', true);
    end if;

    begin
      perform public.omnia_srv_criar_rede(gen_random_uuid(), v_user, t, 'teste-c1', 'Outra', 'outro', 'Outro');
      r := r || jsonb_build_object('item', 'segunda rede = rede_ja_existe', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'segunda rede = rede_ja_existe', 'ok', sqlerrm = 'rede_ja_existe');
    end;

    perform public.omnia_srv_criar_membro(v_master, v_user, 'conf-usuario', 'Usuário de teste', 'usuario');
    begin
      perform public.omnia_srv_master_de(v_user);
      r := r || jsonb_build_object('item', 'master_de de usuário comum = nao_autorizado', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'master_de de usuário comum = nao_autorizado', 'ok', sqlerrm = 'nao_autorizado');
    end;

    begin
      perform public.omnia_srv_criar_membro(v_master, gen_random_uuid(), 'conf-usuario', 'Repetido', 'usuario');
      r := r || jsonb_build_object('item', 'criar_membro repetido = usuario_existe', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'criar_membro repetido = usuario_existe', 'ok', sqlerrm = 'usuario_existe');
    end;

    begin
      perform public.omnia_srv_desativar_membro(v_master, v_master);
      r := r || jsonb_build_object('item', 'desativar o master = nao_pode_desativar_master', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'desativar o master = nao_pode_desativar_master',
        'ok', sqlerrm = 'nao_pode_desativar_master');
    end;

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
