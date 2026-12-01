-- OMNIA, rede intranet, arquivo 05: pastas do servidor e ajustes do master.
--
-- Rode depois do 04. No fim aparece a tabela "omnia_conferencia": todas as
-- linhas precisam ter ok = true.
--
-- O computador que compartilha as pastas publica o próprio IP da rede local
-- e a lista das pastas compartilhadas; os outros computadores da rede leem.
-- O master passa a poder trocar o usuário de um computador e ligar ou
-- desligar "compartilha as pastas" depois do convite.

alter table omnia.dispositivos add column if not exists ip_lan text not null default '';
alter table omnia.dispositivos add column if not exists pastas jsonb not null default '[]'::jsonb;
alter table omnia.dispositivos add column if not exists pastas_em timestamptz;

-- O servidor publica o IP e as pastas. Só vale para quem compartilha.
create or replace function public.omnia_publicar_pastas(
  p_token text, p_rustdesk_id text, p_ip_lan text, p_pastas jsonb)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v omnia.aparelhos_registrados;
  n integer;
begin
  select * into v from omnia._aparelho(p_token, p_rustdesk_id);
  if v.rustdesk_id is null then
    raise exception 'aparelho_nao_registrado';
  end if;
  if p_pastas is null or jsonb_typeof(p_pastas) <> 'array' or jsonb_array_length(p_pastas) > 200
     or exists (select 1 from jsonb_array_elements(p_pastas) e where jsonb_typeof(e) <> 'string') then
    raise exception 'pastas_invalidas';
  end if;
  update omnia.dispositivos
     set ip_lan = left(coalesce(btrim(p_ip_lan), ''), 45),
         pastas = p_pastas,
         pastas_em = now()
   where rustdesk_id = p_rustdesk_id and compartilha_pastas;
  get diagnostics n = row_count;
  if n = 0 then
    raise exception 'nao_compartilha';
  end if;
  return 'ok';
end $$;
revoke all on function public.omnia_publicar_pastas(text, text, text, jsonb) from public;
grant execute on function public.omnia_publicar_pastas(text, text, text, jsonb) to anon, authenticated;

-- Quem está na rede lê o servidor das pastas: ID, nome, IP e pastas.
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
    'ip_lan', s.ip_lan,
    'pastas', s.pastas,
    'atualizado_em', s.pastas_em));
end $$;
revoke all on function public.omnia_pastas_da_rede(text, text) from public;
grant execute on function public.omnia_pastas_da_rede(text, text) to anon, authenticated;

-- Master: troca quem usa um computador (null = sem pessoa).
create or replace function public.omnia_definir_usuario(p_dispositivo_id uuid, p_membro_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me omnia.membros;
begin
  select * into me from omnia._master();
  if p_membro_id is not null and not exists (
       select 1 from omnia.membros where id = p_membro_id and rede_id = me.rede_id and ativo) then
    raise exception 'membro_invalido';
  end if;
  update omnia.dispositivos set membro_id = p_membro_id
   where id = p_dispositivo_id and rede_id = me.rede_id;
  if not found then
    raise exception 'dispositivo_invalido';
  end if;
  insert into omnia.eventos (rede_id, dispositivo_id, membro_id, tipo)
  values (me.rede_id, p_dispositivo_id, p_membro_id, 'usuario_trocado');
end $$;
revoke all on function public.omnia_definir_usuario(uuid, uuid) from public, anon;
grant execute on function public.omnia_definir_usuario(uuid, uuid) to authenticated;

-- Master: liga ou desliga "compartilha as pastas" de um computador.
create or replace function public.omnia_definir_compartilha(p_dispositivo_id uuid, p_compartilha boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me omnia.membros;
begin
  select * into me from omnia._master();
  if coalesce(p_compartilha, false) and exists (
       select 1 from omnia.dispositivos
        where rede_id = me.rede_id and compartilha_pastas and id <> p_dispositivo_id) then
    raise exception 'pastas_em_outro';
  end if;
  update omnia.dispositivos set compartilha_pastas = coalesce(p_compartilha, false)
   where id = p_dispositivo_id and rede_id = me.rede_id;
  if not found then
    raise exception 'dispositivo_invalido';
  end if;
  insert into omnia.eventos (rede_id, dispositivo_id, membro_id, tipo)
  values (me.rede_id, p_dispositivo_id, me.id, 'pastas_mudaram');
end $$;
revoke all on function public.omnia_definir_compartilha(uuid, boolean) from public, anon;
grant execute on function public.omnia_definir_compartilha(uuid, boolean) to authenticated;

-- Conferência ---------------------------------------------------------------
create temp table if not exists omnia_conferencia (item text, ok boolean);
truncate omnia_conferencia;

do $$
declare
  r jsonb := '[]'::jsonb;
  t_s text := repeat('s', 43);
  t_m text := repeat('m', 43);
  v_master uuid := gen_random_uuid();
  v_user uuid := gen_random_uuid();
  v_rede uuid;
  v_srv uuid;
  v_pc uuid;
  e jsonb;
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
    -- Tira a marca de quem compartilha hoje, só dentro do teste.
    update omnia.dispositivos set compartilha_pastas = false where rede_id = v_rede;
    perform public.omnia_registrar_aparelho(t_s, 'teste-d1', 'SRV', 'windows');
    perform public.omnia_registrar_aparelho(t_m, 'teste-d2', 'PC', 'windows');
    insert into omnia.dispositivos (rede_id, rustdesk_id, compartilha_pastas)
    values (v_rede, 'teste-d1', true) returning id into v_srv;
    insert into omnia.dispositivos (rede_id, rustdesk_id, membro_id)
    values (v_rede, 'teste-d2', v_user) returning id into v_pc;

    r := r || jsonb_build_object('item', 'servidor publica IP e pastas',
      'ok', public.omnia_publicar_pastas(t_s, 'teste-d1', '192.168.15.10', '["Documentos","Fotos RH"]') = 'ok');

    begin
      perform public.omnia_publicar_pastas(t_m, 'teste-d2', '1.2.3.4', '["X"]');
      r := r || jsonb_build_object('item', 'quem não compartilha não publica = nao_compartilha', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'quem não compartilha não publica = nao_compartilha', 'ok', sqlerrm = 'nao_compartilha');
    end;

    begin
      perform public.omnia_publicar_pastas(t_s, 'teste-d1', '1.2.3.4', '{"a":1}');
      r := r || jsonb_build_object('item', 'lista inválida = pastas_invalidas', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'lista inválida = pastas_invalidas', 'ok', sqlerrm = 'pastas_invalidas');
    end;

    e := public.omnia_pastas_da_rede(t_m, 'teste-d2');
    r := r || jsonb_build_object('item', 'computador da rede lê o servidor, IP e pastas',
      'ok', (e -> 'servidor' ->> 'rustdesk_id') = 'teste-d1'
            and (e -> 'servidor' ->> 'ip_lan') = '192.168.15.10'
            and (e -> 'servidor' -> 'pastas' ->> 1) = 'Fotos RH'
            and (e -> 'servidor' ->> 'nome') = 'SRV');

    begin
      perform public.omnia_pastas_da_rede(repeat('z', 43), 'teste-d2');
      r := r || jsonb_build_object('item', 'token errado não lê as pastas', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'token errado não lê as pastas', 'ok', sqlerrm = 'aparelho_nao_registrado');
    end;

    perform set_config('request.jwt.claims',
      json_build_object('sub', v_master, 'role', 'authenticated')::text, true);

    perform public.omnia_definir_usuario(v_srv, v_user);
    r := r || jsonb_build_object('item', 'master troca o usuário do computador',
      'ok', (select membro_id from omnia.dispositivos where id = v_srv) = v_user);
    perform public.omnia_definir_usuario(v_srv, null);
    r := r || jsonb_build_object('item', 'master volta o computador para sem pessoa',
      'ok', (select membro_id from omnia.dispositivos where id = v_srv) is null);

    begin
      perform public.omnia_definir_compartilha(v_pc, true);
      r := r || jsonb_build_object('item', 'segundo servidor das pastas = pastas_em_outro', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'segundo servidor das pastas = pastas_em_outro', 'ok', sqlerrm = 'pastas_em_outro');
    end;

    perform public.omnia_definir_compartilha(v_srv, false);
    perform public.omnia_definir_compartilha(v_pc, true);
    r := r || jsonb_build_object('item', 'master passa a marca de pastas para outro computador',
      'ok', (select compartilha_pastas from omnia.dispositivos where id = v_pc)
            and not (select compartilha_pastas from omnia.dispositivos where id = v_srv));

    perform set_config('request.jwt.claims',
      json_build_object('sub', v_user, 'role', 'authenticated')::text, true);
    begin
      perform public.omnia_definir_usuario(v_pc, null);
      r := r || jsonb_build_object('item', 'usuário comum não troca = nao_autorizado', 'ok', false);
    exception when others then
      r := r || jsonb_build_object('item', 'usuário comum não troca = nao_autorizado', 'ok', sqlerrm = 'nao_autorizado');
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
