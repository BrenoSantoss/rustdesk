-- OMNIA, rede intranet, arquivo 06: acesso master e nome do servidor.
--
-- Rode depois do 05. No fim aparece a tabela "omnia_conferencia": todas as
-- linhas precisam ter ok = true.
--
-- Cada computador da rede gera a própria senha de acesso, aplica em si e
-- guarda aqui, no cofre do Supabase (Vault, criptografado). Só o master
-- ativo da mesma rede lê, e cada leitura fica registrada nos eventos.
-- O computador também diz se o OMNIA dele roda como serviço (precisa disso
-- para o acesso de administrador).

alter table omnia.dispositivos add column if not exists acesso_segredo uuid;
alter table omnia.dispositivos add column if not exists acesso_em timestamptz;
alter table omnia.dispositivos add column if not exists servico_ativo boolean not null default false;
alter table omnia.dispositivos add column if not exists servico_em timestamptz;

-- Saiu da rede (removido, ID liberado): a senha sai do cofre junto.
create or replace function omnia._apagar_segredo()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.acesso_segredo is not null then
    delete from vault.secrets where id = old.acesso_segredo;
  end if;
  return old;
end $$;
revoke all on function omnia._apagar_segredo() from public, anon, authenticated;
drop trigger if exists dispositivos_apagar_segredo on omnia.dispositivos;
create trigger dispositivos_apagar_segredo after delete on omnia.dispositivos
  for each row execute function omnia._apagar_segredo();

-- O computador guarda a senha do acesso master (null = mantém) e diz se o
-- serviço do OMNIA está ativo.
create or replace function public.omnia_informar_acesso(
  p_token text, p_rustdesk_id text, p_senha text, p_servico boolean)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v omnia.aparelhos_registrados;
  d omnia.dispositivos;
  s uuid;
begin
  select * into v from omnia._aparelho(p_token, p_rustdesk_id);
  if v.rustdesk_id is null then
    raise exception 'aparelho_nao_registrado';
  end if;
  select * into d from omnia.dispositivos where rustdesk_id = p_rustdesk_id;
  if d.id is null then
    raise exception 'fora_da_rede';
  end if;
  if p_senha is not null then
    if p_senha !~ '^[A-Za-z0-9]{16,128}$' then
      raise exception 'senha_invalida';
    end if;
    if d.acesso_segredo is not null
       and exists (select 1 from vault.secrets where id = d.acesso_segredo) then
      perform vault.update_secret(d.acesso_segredo, p_senha);
      s := d.acesso_segredo;
    else
      s := vault.create_secret(
        p_senha,
        'omnia-acesso-' || d.id::text || '-' || floor(extract(epoch from clock_timestamp()))::bigint,
        'Senha do acesso master do computador ' || d.rustdesk_id);
    end if;
    update omnia.dispositivos set acesso_segredo = s, acesso_em = now() where id = d.id;
  end if;
  update omnia.dispositivos
     set servico_ativo = coalesce(p_servico, false), servico_em = now()
   where id = d.id;
  return 'ok';
end $$;
revoke all on function public.omnia_informar_acesso(text, text, text, boolean) from public;
grant execute on function public.omnia_informar_acesso(text, text, text, boolean) to anon, authenticated;

-- Master: a senha do acesso a um computador da rede dele.
create or replace function public.omnia_senha_de(p_rustdesk_id text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  me omnia.membros;
  d omnia.dispositivos;
  r text;
begin
  select * into me from omnia._master();
  select * into d from omnia.dispositivos
   where rustdesk_id = p_rustdesk_id and rede_id = me.rede_id;
  if d.id is null then
    raise exception 'dispositivo_invalido';
  end if;
  if d.acesso_segredo is not null then
    select decrypted_secret into r from vault.decrypted_secrets where id = d.acesso_segredo;
  end if;
  if r is null then
    raise exception 'sem_acesso_master';
  end if;
  insert into omnia.eventos (rede_id, dispositivo_id, membro_id, tipo)
  values (me.rede_id, d.id, me.id, 'acesso_master');
  return r;
end $$;
revoke all on function public.omnia_senha_de(text) from public, anon;
grant execute on function public.omnia_senha_de(text) to authenticated;

-- "Pessoas e computadores": igual ao 03, mais acesso_master e servico_ativo.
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
               'compartilha_pastas', d.compartilha_pastas, 'visto_em', a.visto_em,
               'acesso_master', d.acesso_segredo is not null,
               'servico_ativo', d.servico_ativo)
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

-- Servidor das pastas: igual ao 05, mais o nome do Windows (host), para os
-- outros computadores usarem \\SVC-SERVIDOR\pasta com o login já guardado.
create or replace function public.omnia_pastas_da_rede(p_token text, p_rustdesk_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v omnia.aparelhos_registrados;
  eu omnia.dispositivos;
  s omnia.dispositivos;
  a omnia.aparelhos_registrados;
begin
  select * into v from omnia._aparelho(p_token, p_rustdesk_id);
  if v.rustdesk_id is null then
    raise exception 'aparelho_nao_registrado';
  end if;
  select * into eu from omnia.dispositivos where rustdesk_id = p_rustdesk_id;
  if eu.id is null then
    raise exception 'dispositivo_invalido';
  end if;
  select * into s from omnia.dispositivos where rede_id = eu.rede_id and compartilha_pastas;
  if s.id is null then
    return jsonb_build_object('servidor', null);
  end if;
  select * into a from omnia.aparelhos_registrados where rustdesk_id = s.rustdesk_id;
  return jsonb_build_object('servidor', jsonb_build_object(
    'rustdesk_id', s.rustdesk_id,
    'nome', coalesce(nullif(s.apelido, ''), nullif(a.nome_original, ''), s.rustdesk_id),
    'host', a.nome_original,
    'ip_lan', s.ip_lan,
    'pastas', s.pastas,
    'atualizado_em', s.pastas_em));
end $$;
revoke all on function public.omnia_pastas_da_rede(text, text) from public;
grant execute on function public.omnia_pastas_da_rede(text, text) to anon, authenticated;

-- Conferência ---------------------------------------------------------------
create temp table if not exists omnia_conferencia (item text, ok boolean);
truncate omnia_conferencia;

do $$
declare
  r jsonb := '[]'::jsonb;
  t_a text := repeat('a', 43);
  t_b text := repeat('b', 43);
  t_f text := repeat('f', 43);
  v_master uuid := gen_random_uuid();
  v_user uuid := gen_random_uuid();
  v_rede uuid;
  v_a uuid;
  v_seg uuid;
  e jsonb;
  d jsonb;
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
    update omnia.dispositivos set compartilha_pastas = false where rede_id = v_rede;
    perform public.omnia_registrar_aparelho(t_a, 'teste-a', 'PC-A', 'windows');
    perform public.omnia_registrar_aparelho(t_b, 'teste-b', 'SVC-TESTE', 'windows');
    perform public.omnia_registrar_aparelho(t_f, 'teste-f', 'FORA', 'windows');
    insert into omnia.dispositivos (rede_id, rustdesk_id, membro_id)
    values (v_rede, 'teste-a', v_user) returning id into v_a;
    insert into omnia.dispositivos (rede_id, rustdesk_id, compartilha_pastas)
    values (v_rede, 'teste-b', true);

    -- Duas instruções: numa só, a subconsulta enxerga a foto de antes da
    -- função gravar.
    r := r || jsonb_build_object('item', 'computador da rede guarda a senha e o serviço',
      'ok', public.omnia_informar_acesso(t_a, 'teste-a', 'Abcdefgh12345678XYZ', true) = 'ok');
    r := r || jsonb_build_object('item', 'o cadastro marca a senha guardada e o serviço ativo',
      'ok', (select acesso_segredo is not null and servico_ativo
               from omnia.dispositivos where id = v_a));
    select acesso_segredo into v_seg from omnia.dispositivos where id = v_a;
    r := r || jsonb_build_object('item', 'a senha fica criptografada no cofre',
      'ok', exists (select 1 from vault.secrets where id = v_seg)
            and (select decrypted_secret from vault.decrypted_secrets where id = v_seg) = 'Abcdefgh12345678XYZ');

    begin
      perform public.omnia_informar_acesso(t_f, 'teste-f', 'Abcdefgh12345678XYZ', true);
      r := r || jsonb_build_object('item', 'fora da rede = fora_da_rede', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'fora da rede = fora_da_rede', 'ok', sqlerrm = 'fora_da_rede');
    end;

    begin
      perform public.omnia_informar_acesso(repeat('z', 43), 'teste-a', 'Abcdefgh12345678XYZ', true);
      r := r || jsonb_build_object('item', 'token errado não grava senha', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'token errado não grava senha', 'ok', sqlerrm = 'aparelho_nao_registrado');
    end;

    begin
      perform public.omnia_informar_acesso(t_a, 'teste-a', 'curta', true);
      r := r || jsonb_build_object('item', 'senha fora do formato = senha_invalida', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'senha fora do formato = senha_invalida', 'ok', sqlerrm = 'senha_invalida');
    end;

    perform public.omnia_informar_acesso(t_a, 'teste-a', null, false);
    r := r || jsonb_build_object('item', 'só o serviço muda quando a senha vem vazia',
      'ok', (select acesso_segredo = v_seg and not servico_ativo from omnia.dispositivos where id = v_a));

    perform set_config('request.jwt.claims',
      json_build_object('sub', v_master, 'role', 'authenticated')::text, true);

    r := r || jsonb_build_object('item', 'master lê a senha do computador',
      'ok', public.omnia_senha_de('teste-a') = 'Abcdefgh12345678XYZ');
    r := r || jsonb_build_object('item', 'cada leitura vira evento acesso_master',
      'ok', exists (select 1 from omnia.eventos where dispositivo_id = v_a and tipo = 'acesso_master'));

    perform public.omnia_informar_acesso(t_a, 'teste-a', 'Nova12345678abcdXYZ', true);
    r := r || jsonb_build_object('item', 'senha nova substitui no mesmo segredo',
      'ok', public.omnia_senha_de('teste-a') = 'Nova12345678abcdXYZ'
            and (select acesso_segredo from omnia.dispositivos where id = v_a) = v_seg);

    begin
      perform public.omnia_senha_de('teste-b');
      r := r || jsonb_build_object('item', 'sem senha guardada = sem_acesso_master', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'sem senha guardada = sem_acesso_master', 'ok', sqlerrm = 'sem_acesso_master');
    end;

    e := public.omnia_painel();
    select x into d from jsonb_array_elements(e -> 'dispositivos') x where x ->> 'rustdesk_id' = 'teste-a';
    r := r || jsonb_build_object('item', 'painel mostra acesso master e serviço',
      'ok', (d ->> 'acesso_master')::boolean and (d ->> 'servico_ativo')::boolean);

    e := public.omnia_pastas_da_rede(t_a, 'teste-a');
    r := r || jsonb_build_object('item', 'pastas da rede trazem o nome do Windows do servidor',
      'ok', (e -> 'servidor' ->> 'host') = 'SVC-TESTE');

    perform set_config('request.jwt.claims',
      json_build_object('sub', v_user, 'role', 'authenticated')::text, true);
    begin
      perform public.omnia_senha_de('teste-a');
      r := r || jsonb_build_object('item', 'usuário comum não lê senha = nao_autorizado', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'usuário comum não lê senha = nao_autorizado', 'ok', sqlerrm = 'nao_autorizado');
    end;

    delete from omnia.dispositivos where id = v_a;
    r := r || jsonb_build_object('item', 'computador removido leva a senha junto',
      'ok', not exists (select 1 from vault.secrets where id = v_seg));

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
