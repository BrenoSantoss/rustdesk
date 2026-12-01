# OMNIA fase 2a: rede intranet com convite — Plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** O master cria a rede e os usuários, convida computadores da lista "Acessar outro computador", e o computador convidado só clica em Aceitar para entrar na rede.

**Architecture:** Cadastro no Supabase com tabelas no esquema privado `omnia` (RLS ligada e sem políticas) e acesso só por funções `security definer` no esquema `public`. As funções do aparelho usam um token gerado no próprio OMNIA como credencial. As do master usam o login do Supabase Auth. Uma Edge Function `omnia-admin` cuida do que precisa da chave de serviço: criar a rede e mexer em usuários do Auth. No app, uma camada pura (modelos, regras, API HTTP, controlador) é testada com `flutter test`, e uma camada fina de cola liga tudo ao `bind` e às telas.

**Tech Stack:** Flutter 3.24.5 / Dart, pacote `http` ^1.1.0 (já no `pubspec`), Supabase (Postgres 15, PostgREST, Auth, Edge Functions em Deno/TypeScript), `pgcrypto`.

**Spec:** `docs/superpowers/specs/2026-12-01-omnia-rede-intranet-convite-design.md`, que revisa a fase 2 de `docs/superpowers/specs/2026-11-30-omnia-rede-e-interface-design.md`.

## Global Constraints

- Senhas nunca ficam gravadas em texto: nem no banco, nem em log, nem em configuração. Só o refresh token do master é guardado, e só com "lembrar".
- O agente não digita nem cria senhas: quem digita é o Breno, no app.
- A chave `anon` pode ir no app. A chave de serviço fica só dentro da Edge Function (variável `SUPABASE_SERVICE_ROLE_KEY`, que o Supabase já fornece).
- Sem dependência nova no `pubspec`. O resumo do token é calculado no banco (`extensions.digest(token, 'sha256')`).
- Arquivos que importam `bind`/`gFFI` (cola) ficam separados dos arquivos testados, que importam só Flutter, `http` e `omnia/palette.dart`. Os testes do OMNIA têm que rodar com `flutter test` neste PC, sem a ponte.
- Sem o cadastro (URL vazia, Supabase fora do ar ou projeto pausado), o RustDesk e as pastas funcionam como hoje, e o app mostra "Sem contato com o cadastro da rede" no cartão da rede.
- Uma rede por projeto do Supabase: `criar_rede` recusa se já existe rede.
- Usuário da rede: `^[a-z0-9._-]{3,32}$` (o app converte para minúsculas antes de validar). E-mail sintético: `<usuario>@<rede_id>.omnia.invalid`.
- Senha de usuário e de master: 8 ou mais caracteres, com número, maiúscula e minúscula (as mesmas regras de `accessPasswordProblems`).
- Convite: vale 7 dias; só um `pendente` por computador e rede; só um computador com `compartilha_pastas` por rede.
- Texto em português do Brasil, no tom do app: direto, sem pedir desculpas, dizendo o que fazer. Paleta A (`OmniaPalette`).
- Sem mudança em Rust nesta fase.

## Review Focus

1. **Cadastro fora do ar ou projeto pausado:** o laço de 30 s não pode travar a tela nem encher a tela de erros. O cartão mostra "Sem contato com o cadastro da rede" e volta sozinho quando o cadastro responde. Teste: `OmniaRede: falha de rede vira semContato e se recupera` (Task 6).
2. **Convite para um computador com o OMNIA antigo ou ainda não registrado:** o convite fica "Aguardando o computador abrir o OMNIA", e o computador vê o convite quando registra. Testes: a conferência SQL de `omnia_convidar` com destino não registrado (Task 2) e `Painel: convite de destino não registrado` (Task 4).
3. **Sessão do master expirada no meio do uso:** uma chamada com 401 renova com o refresh token uma vez e repete. Se a renovação falhar, pede o login de novo, sem perder o resto do estado. Teste: `OmniaRede: 401 renova a sessão e repete uma vez` (Task 6).
4. **Usuário com maiúscula, acento ou espaço:** o app normaliza para minúsculas e recusa o resto com uma mensagem clara, antes de chamar a função; o SQL recusa igual. Testes: `validarUsuario` (Task 4) e a conferência SQL do `check` (Task 1).
5. **Mesmo aparelho registrando duas vezes** (o app aberto de novo, ou dois processos): com o mesmo token, o registro é idempotente; com outro token, devolve `ja_registrado`. Teste: a conferência SQL de `omnia_registrar_aparelho` (Task 1).

---

### Task 1: SQL do esquema e das funções do aparelho

**Files:**
- Create: `supabase/omnia/01-esquema.sql`
- Create: `supabase/omnia/02-aparelho.sql`

**Interfaces:**
- Produces (tabelas em `omnia`): `redes(id uuid, nome, criada_em)` com índice único `((true))` (uma rede só); `membros(id uuid → auth.users, rede_id, usuario check ^[a-z0-9._-]{3,32}$, nome, nivel in master/tecnico/usuario, permissoes jsonb, ativo, criado_em, unique(rede_id, usuario))`; `aparelhos_registrados(rustdesk_id pk, token_hash, nome_original, tipo in windows/android, registrado_em, visto_em)`; `dispositivos(id, rede_id, rustdesk_id unique → aparelhos_registrados on delete cascade, apelido, membro_id → membros on delete set null, compartilha_pastas, criado_em)` com índice único `(rede_id) where compartilha_pastas`; `convites(id, rede_id, rustdesk_id_destino, membro_id, compartilha_pastas, criado_por → membros, criado_em, expira_em default now()+7 days, situacao in pendente/aceito/recusado/cancelado/expirado, decidido_em)` com índice único `(rede_id, rustdesk_id_destino) where situacao='pendente'`; `eventos(id bigserial, rede_id, dispositivo_id, membro_id, tipo, em)`.
- Produces (auxiliares em `omnia`, sem `execute` para `anon`/`authenticated`): `omnia._hash(text) returns text` (hex do sha256); `omnia._aparelho(p_token text, p_rustdesk_id text) returns omnia.aparelhos_registrados` (a linha se o token confere, senão `null`); `omnia._estado(p_rustdesk_id text) returns jsonb`.
- Produces (RPCs em `public`, `security definer`, `set search_path = ''`, `execute` para `anon` e `authenticated`):
  - `omnia_registrar_aparelho(p_token text, p_rustdesk_id text, p_nome text, p_tipo text) returns text`, que devolve `'ok'` ou `'ja_registrado'`. Recusa token com menos de 32 caracteres (`token_invalido`).
  - `omnia_meu_estado(p_token text, p_rustdesk_id text) returns jsonb`.
  - `omnia_responder_convite(p_token text, p_rustdesk_id text, p_convite_id uuid, p_aceitar boolean) returns jsonb`.
- O JSON de estado (`omnia._estado`), usado pelo app (Task 4):
  `{"registrado": true, "rede": {"id","nome"} | null, "membro": {"usuario","nome","nivel"} | null, "compartilha_pastas": bool, "convites": [{"id","rede_nome","convidado_por","usuario" | null,"compartilha_pastas","expira_em"}]}`. Sem token válido: `{"registrado": false}`.
- Erros: `raise exception '<codigo>'`, com códigos `token_invalido`, `aparelho_nao_registrado`, `convite_invalido`, `convite_expirado` e `pastas_em_outro`.

- [ ] **Step 1: Escrever `01-esquema.sql`**

  Contém `create extension if not exists pgcrypto with schema extensions`, `create schema if not exists omnia`, as tabelas e índices acima, e `enable row level security` em todas, sem políticas. Também `revoke all on schema omnia from anon, authenticated` e `omnia._hash`.

  Termina com o bloco de conferência no padrão abaixo. O editor do Supabase mostra só o último resultado. Tudo roda num sub-bloco que desfaz as escritas no fim, e o resultado sai numa tabela temporária:

  ```sql
  create temp table if not exists omnia_conferencia(item text, ok boolean);
  truncate omnia_conferencia;
  do $$
  declare r jsonb := '[]';
  begin
    begin
      -- testes aqui; cada um faz r := r || jsonb_build_object('item', '...', 'ok', <bool>)
      raise exception 'desfazer';
    exception when raise_exception then
      if sqlerrm <> 'desfazer' then raise; end if;
    end;
    insert into omnia_conferencia select x->>'item', (x->>'ok')::boolean from jsonb_array_elements(r) x;
  end $$;
  select * from omnia_conferencia;
  ```

  Conferências da Task 1, parte 1:
  - `usuario 'Ana Maria' recusado pelo check`;
  - `segunda rede recusada pelo índice único`;
  - `_hash('abc') = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'`.

- [ ] **Step 2: Escrever `02-aparelho.sql`** com `omnia._aparelho`, `omnia._estado` e as três RPCs.

  Regras que as RPCs seguem:
  - `omnia_meu_estado` atualiza `visto_em` e marca `expirado` os convites vencidos daquele destino antes de montar a lista.
  - `omnia_responder_convite` com aceitar:
    - exige o convite `pendente`, não vencido e com `rustdesk_id_destino = p_rustdesk_id`;
    - se `compartilha_pastas` e outro dispositivo da rede já tem a marca, devolve `pastas_em_outro`;
    - faz `insert ... on conflict (rustdesk_id) do update` em `dispositivos`, marca o convite como `aceito` com `decidido_em`, grava o evento `entrou_na_rede` e devolve `omnia._estado`.
  - Recusando, marca `recusado`, grava o evento `recusou_convite` e devolve o estado.

  Termina com a conferência, cada item com `ok`:
  - `registrar novo = ok`;
  - `registrar de novo com o mesmo token = ok`;
  - `registrar com outro token = ja_registrado`;
  - `token curto = erro token_invalido`;
  - `meu_estado sem token válido = registrado false`;
  - `meu_estado lista o convite pendente`;
  - `convite vencido sai da lista e vira expirado`;
  - `aceitar liga o dispositivo ao membro e marca aceito`;
  - `aceitar convite de outro rustdesk_id = convite_invalido`;
  - `aceitar com pastas quando outro já compartilha = pastas_em_outro`;
  - `recusar marca recusado`.

  Os testes criam um usuário em `auth.users` (só `id` e `email`), a rede, o membro e o convite dentro do sub-bloco desfeito.

- [ ] **Step 3: Conferir a sintaxe sem banco**

  Run: `git diff --stat` e ler os dois arquivos inteiros, conferindo cada `$$` fechado, `set search_path = ''`, nomes com o esquema (`omnia.`, `extensions.`) e cada `grant execute`.
  Expected: nenhuma referência sem esquema dentro das funções `security definer`.

- [ ] **Step 4: Commit**

  ```bash
  git add supabase/omnia/01-esquema.sql supabase/omnia/02-aparelho.sql
  git commit -m "feat(omnia): SQL da rede (esquema e funções do aparelho) com conferência"
  ```

### Task 2: SQL das funções do master e do serviço

**Files:**
- Create: `supabase/omnia/03-master.sql`
- Create: `supabase/omnia/04-servico.sql`

**Interfaces:**
- Consumes: as tabelas e auxiliares da Task 1.
- Produces (`omnia`, sem `execute` público): `omnia._master() returns omnia.membros`, que devolve o membro de `auth.uid()` com `nivel = 'master'` e `ativo`, senão `raise exception 'nao_autorizado'`.
- Produces (RPCs em `public`, `security definer`, `execute` só para `authenticated`):
  - `omnia_painel() returns jsonb`, que devolve:
    `{"rede": {"id","nome"}, "eu": {"id","usuario","nome"}, "membros": [{"id","usuario","nome","nivel","ativo"}], "dispositivos": [{"id","rustdesk_id","apelido","nome_original","tipo","membro_id","membro_usuario","compartilha_pastas","visto_em"}], "convites": [{"id","rustdesk_id_destino","membro_id","usuario","compartilha_pastas","situacao","criado_em","expira_em","destino_registrado"}]}`.
    Os convites são os pendentes mais os 20 últimos decididos.
  - `omnia_convidar(p_rustdesk_id text, p_membro_id uuid, p_compartilha boolean) returns jsonb`, que devolve `{"id","destino_registrado"}`. Erros: `ja_na_rede`, `convite_pendente`, `pastas_em_outro` e `membro_invalido` (membro de outra rede ou inativo).
  - `omnia_cancelar_convite(p_id uuid) returns void`.
  - `omnia_renomear(p_dispositivo_id uuid, p_apelido text) returns void`, com o apelido aparado e de até 40 caracteres.
  - `omnia_editar_membro(p_membro_id uuid, p_nome text, p_nivel text) returns void`. Erros: `membro_invalido` e `nao_pode_mudar_master` (o master não muda o próprio nível).
  - `omnia_liberar_id(p_rustdesk_id text) returns void`, que apaga o registro do aparelho e, por cascata, o dispositivo.
  - `omnia_remover_aparelho(p_dispositivo_id uuid) returns void`.
- Produces (RPCs em `public`, `execute` só para `service_role`):
  - `omnia_srv_criar_rede(p_rede_id uuid, p_user_id uuid, p_token text, p_rustdesk_id text, p_nome_rede text, p_usuario text, p_nome text) returns jsonb`, que devolve `{"rede_id"}`. Erros: `rede_ja_existe` e `aparelho_nao_registrado`. Cria a rede, o membro master com as 6 permissões `true` (chaves `pastas`, `ver_computadores`, `acessar_computadores`, `desconectar`, `sair_da_conta`, `configuracoes`), o dispositivo do aparelho ligado ao master e o evento `rede_criada`.
  - `omnia_srv_master_de(p_user_id uuid) returns jsonb`, que devolve `{"rede_id"}` ou erro `nao_autorizado`.
  - `omnia_srv_criar_membro(p_master uuid, p_user_id uuid, p_usuario text, p_nome text, p_nivel text) returns jsonb`, que devolve `{"id"}`. Erro: `usuario_existe`.
  - `omnia_srv_membro(p_master uuid, p_membro_id uuid) returns jsonb`, que devolve `{"id","usuario"}`. Erro: `membro_invalido`.
  - `omnia_srv_desativar_membro(p_master uuid, p_membro_id uuid) returns void`. Recusa desativar o próprio master (`nao_pode_desativar_master`).

- [ ] **Step 1: Escrever `03-master.sql`**, com a conferência no padrão da Task 1. A conferência simula o login com `perform set_config('request.jwt.claims', json_build_object('sub', <uuid>, 'role', 'authenticated')::text, true)`. Itens:
  - `painel sem login = nao_autorizado`;
  - `painel de usuário comum = nao_autorizado`;
  - `painel do master traz membros, dispositivos e convites`;
  - `convidar destino não registrado = destino_registrado false`;
  - `convidar de novo = convite_pendente`;
  - `convidar quem já está na rede = ja_na_rede`;
  - `convidar com pastas quando outro compartilha = pastas_em_outro`;
  - `cancelar marca cancelado`;
  - `renomear grava o apelido aparado`;
  - `editar_membro muda nome e nível; o próprio master = nao_pode_mudar_master`;
  - `liberar_id apaga registro e dispositivo`.

- [ ] **Step 2: Escrever `04-servico.sql`**, com a conferência. Itens:
  - `criar_rede cria rede, master e dispositivo`;
  - `segunda rede = rede_ja_existe`;
  - `criar_rede com aparelho não registrado = aparelho_nao_registrado`;
  - `master_de de usuário comum = nao_autorizado`;
  - `criar_membro repetido = usuario_existe`;
  - `desativar o master = nao_pode_desativar_master`.

- [ ] **Step 3: Conferir a sintaxe sem banco.** Mesmo critério do Step 3 da Task 1, mais: cada função `omnia_srv_*` com `revoke execute ... from public, anon, authenticated` e `grant execute ... to service_role`.

- [ ] **Step 4: Commit**

  ```bash
  git add supabase/omnia/03-master.sql supabase/omnia/04-servico.sql
  git commit -m "feat(omnia): SQL do master e do serviço (painel, convite, criar rede) com conferência"
  ```

### Task 3: Edge Function `omnia-admin` e o roteiro do Breno

**Files:**
- Create: `supabase/functions/omnia-admin/index.ts`
- Create: `supabase/omnia/LEIA-ME.md`

**Interfaces:**
- Consumes: `omnia_srv_*` (Task 2).
- Produces: `POST /functions/v1/omnia-admin` com o corpo `{"acao": ..., ...}`. As respostas são `200 {...}` ou `4xx {"erro": "<codigo>"}`:
  - `criar_rede {token, rustdesk_id, nome_rede, usuario, nome, senha}` → `{"rede_id"}`. É chamada com a chave `anon` como Bearer.
  - `criar_usuario {usuario, nome, nivel, senha}` → `{"id"}`. É chamada com o access token do master.
  - `trocar_senha {membro_id, senha}` → `{}`.
  - `desativar_membro {membro_id}` → `{}`.

- [ ] **Step 1: Escrever `index.ts`**, com `Deno.serve` e `createClient` de `jsr:@supabase/supabase-js@2`. O cliente admin usa `SUPABASE_URL` e `SUPABASE_SERVICE_ROLE_KEY`.
  - O master vem de `admin.auth.getUser(<jwt do Authorization>)` mais `rpc('omnia_srv_master_de')`.
  - `criar_rede` faz, nesta ordem:
    1. `crypto.randomUUID()` gera o `rede_id`;
    2. `admin.auth.admin.createUser({ email: `${usuario}@${redeId}.omnia.invalid`, password: senha, email_confirm: true })`;
    3. `rpc('omnia_srv_criar_rede', ...)`;
    4. se a RPC falhar, `admin.auth.admin.deleteUser(id)` e devolve o erro.
  - `criar_usuario` segue o mesmo modelo, com `omnia_srv_criar_membro`.
  - `desativar_membro` chama `omnia_srv_desativar_membro` e depois `updateUserById(id, { ban_duration: '876000h' })`.
  - Valida `senha.length >= 8` (`senha_fraca`) e `usuario` com a mesma expressão do SQL (`usuario_invalido`).
  - Nunca registra a senha em `console.log`.
  - Inclui CORS liberado para `POST` e `OPTIONS`.

- [ ] **Step 2: Escrever `supabase/omnia/LEIA-ME.md`**, o roteiro do Breno em passos numerados:
  1. Criar o projeto novo.
  2. **Authentication → Sign In / Providers → Email:** ligado, "Confirm email" desligado e "Allow new users to sign up" **desligado**, para ninguém se cadastrar sozinho com a chave pública.
  3. Colar `01` a `04` no SQL Editor, em ordem. Cada um termina numa tabela de conferência com todos os `ok = true`.
  4. Criar a função `omnia-admin` (Edge Functions → Deploy a new function → Via Editor), colar o `index.ts` e deixar "Verify JWT" ligado.
  5. Passar a URL e a chave `anon` em Settings → API.

  Tem também uma seção "Se der errado", com o que fazer quando uma conferência vem `false`.

- [ ] **Step 3: Conferir.** Ler o `index.ts` inteiro procurando `senha` em log, chamada sem `await` ou ação sem conferir o master. Se o `deno` existir no PC, rodar `deno check supabase/functions/omnia-admin/index.ts`; se não existir, registrar no ledger que a conferência é a leitura e o primeiro uso.

  Expected: nenhuma ocorrência de senha em log; toda ação, menos `criar_rede`, passa pela conferência do master.

- [ ] **Step 4: Commit**

  ```bash
  git add supabase/functions/omnia-admin/index.ts supabase/omnia/LEIA-ME.md
  git commit -m "feat(omnia): função omnia-admin (criar rede e usuários) e roteiro do Supabase"
  ```

### Task 4: Modelos, regras e token (Dart puro)

**Files:**
- Create: `flutter/lib/omnia/rede/modelos.dart`
- Create: `flutter/lib/omnia/rede/regras.dart`
- Test: `flutter/test/omnia_rede_modelos_test.dart`

**Interfaces:**
- Produces:
  - `class Convite { String id, redeNome, convidadoPor; String? usuario; bool compartilhaPastas; DateTime expiraEm; factory Convite.fromJson(Map<String, dynamic>); }`
  - `class EstadoAparelho { bool registrado; String? redeId, redeNome; String? usuario, nomeMembro, nivel; bool compartilhaPastas; List<Convite> convites; bool get naRede; bool get souMaster; factory EstadoAparelho.fromJson(Map<String, dynamic>); }`
  - `class Membro { String id, usuario, nome, nivel; bool ativo; }`
  - `class DispositivoRede { String id, rustdeskId, apelido, nomeOriginal, tipo; String? membroId, membroUsuario; bool compartilhaPastas; DateTime? vistoEm; String get nomeMostrado; }`, onde o nome mostrado é o apelido, senão o nome original, senão o ID.
  - `class ConviteEnviado { String id, rustdeskIdDestino, situacao; String? membroId, usuario; bool compartilhaPastas, destinoRegistrado; DateTime criadoEm, expiraEm; }`
  - `class Painel { String redeId, redeNome, euId; List<Membro> membros; List<DispositivoRede> dispositivos; List<ConviteEnviado> convites; DispositivoRede? noId(String rustdeskId); ConviteEnviado? pendentePara(String rustdeskId); DispositivoRede? servidorDasPastas; factory Painel.fromJson(...); }`, todos com `fromJson`.
  - Em `regras.dart`:
    - `String normalizarUsuario(String s)`, que apara e passa para minúsculas;
    - `String? validarUsuario(String s)`, que devolve `null` ou a mensagem;
    - `String? validarNomeRede(String s)`, de 2 a 40 caracteres depois de aparar;
    - `List<String> problemasSenha(String senha, String confirmacao)`;
    - `String emailSintetico(String usuario, String redeId)`;
    - `String gerarToken([Random? r])`, com 32 bytes de `Random.secure()` em base64url sem `=` (43 caracteres);
    - `enum SituacaoConvidar { podeConvidar, naRede, pendente, souEu }` e `SituacaoConvidar situacaoConvidar(Painel p, String rustdeskId, String meuRustdeskId)`;
    - `String mensagemErro(String codigo)`, que traduz os códigos das Tasks 1 a 3 e devolve "Não deu certo (<codigo>). Tente de novo." para os desconhecidos.

- [ ] **Step 1: Escrever os testes**, com as asserções exatas:
  - `EstadoAparelho.fromJson({'registrado': false})` → `registrado false`, `naRede false`, `convites` vazio.
  - Estado com rede, membro `nivel: 'master'` e um convite → `naRede true`, `souMaster true` e `convites.first.usuario == 'joao'`. Com `usuario: null` → `null`, que a tela mostra como sem pessoa.
  - `Painel: convite de destino não registrado` → `pendentePara('123').destinoRegistrado == false`.
  - `Painel.servidorDasPastas`: o dispositivo com `compartilha_pastas`; sem nenhum, `null`.
  - `DispositivoRede.nomeMostrado` nas três situações (apelido, nome original, ID).
  - `validarUsuario`: `'ana.recepcao'` → `null`; `'Ana Maria'` depois de normalizar → mensagem com "espaço"; `'jo'` → mensagem de tamanho; `'joão'` → mensagem de "letras sem acento".
  - `validarNomeRede('G')` → mensagem; `validarNomeRede(' GS ')` → `null`.
  - `problemasSenha('Omnia2026', 'Omnia2026')` vazio; `'omnia2026'` → contém a de maiúscula; confirmação diferente → contém "As duas senhas não são iguais".
  - `emailSintetico('ana', 'r1')` == `'ana@r1.omnia.invalid'`.
  - `gerarToken()` tem 43 caracteres, casa com `^[A-Za-z0-9_-]{43}$`, e dois tokens seguidos são diferentes.
  - `situacaoConvidar`: o próprio ID → `souEu`; um ID na rede → `naRede`; um ID com convite pendente → `pendente`; outro → `podeConvidar`.
  - `mensagemErro('convite_pendente')` == `'Este computador já tem um convite esperando resposta.'`; um código desconhecido termina com `'(xyz). Tente de novo.'`.

- [ ] **Step 2: Rodar e ver falhar**

  Run: `flutter test test/omnia_rede_modelos_test.dart`
  Expected: FAIL, com o erro de carregar `lib/omnia/rede/modelos.dart`.

- [ ] **Step 3: Implementar `modelos.dart` e `regras.dart`.** Datas com `DateTime.parse(...).toLocal()`. As mensagens de `mensagemErro` cobrem todos os códigos citados nas Tasks 1 a 3, no tom do app.

- [ ] **Step 4: Rodar e ver passar**

  Run: `flutter test test/omnia_rede_modelos_test.dart`
  Expected: PASS.

- [ ] **Step 5: Commit**

  ```bash
  git add flutter/lib/omnia/rede/modelos.dart flutter/lib/omnia/rede/regras.dart flutter/test/omnia_rede_modelos_test.dart
  git commit -m "feat(omnia): modelos e regras da rede (convite, usuário, token) com testes"
  ```

### Task 5: Cliente HTTP do cadastro

**Files:**
- Create: `flutter/lib/omnia/rede/api.dart`
- Test: `flutter/test/omnia_rede_api_test.dart`

**Interfaces:**
- Consumes: os modelos da Task 4; as RPCs e a função das Tasks 1 a 3.
- Produces:
  - `class OmniaRedeErro implements Exception { final String codigo; final int? status; String get mensagem => mensagemErro(codigo); }`, com `codigo == 'sem_contato'` para falha de rede ou timeout.
  - `class SessaoMaster { final String accessToken, refreshToken; final DateTime expiraEm; }`
  - `class OmniaRedeApi`, com o construtor `OmniaRedeApi({required String url, required String anonKey, http.Client? client, Duration timeout = const Duration(seconds: 10)})` e estes métodos:
    - `registrar({required String token, required String rustdeskId, required String nome, required String tipo}) → Future<String>`;
    - `meuEstado({token, rustdeskId}) → Future<EstadoAparelho>`;
    - `responderConvite({token, rustdeskId, required String conviteId, required bool aceitar}) → Future<EstadoAparelho>`;
    - `entrar({required String usuario, required String senha, required String redeId}) → Future<SessaoMaster>`;
    - `renovar(String refreshToken) → Future<SessaoMaster>`;
    - `painel(SessaoMaster s) → Future<Painel>`;
    - `convidar(SessaoMaster s, {required String rustdeskId, String? membroId, required bool compartilhaPastas}) → Future<void>`;
    - `cancelarConvite(s, String id)`, `renomear(s, String dispositivoId, String apelido)`, `liberarId(s, String rustdeskId)` e `removerAparelho(s, String dispositivoId)`, todos `→ Future<void>`;
    - `criarRede({token, rustdeskId, required String nomeRede, required String usuario, required String nome, required String senha}) → Future<String>`;
    - `criarUsuario(s, {usuario, nome, nivel, senha})`, `editarMembro(s, String membroId, {required String nome, required String nivel})` (RPC `omnia_editar_membro`), `trocarSenha(s, String membroId, String senha)` e `desativarMembro(s, String membroId)`.
- Protocolo:
  - **RPC:** `POST {url}/rest/v1/rpc/<nome>`, com os cabeçalhos `apikey: anon`, `Authorization: Bearer <anon ou accessToken>` e `Content-Type: application/json`. O corpo leva os parâmetros com o prefixo `p_`.
  - **Erro do PostgREST:** um corpo `{"message":"<codigo>"}` vira `OmniaRedeErro(codigo)`. O status 401 vira `OmniaRedeErro('sessao_expirada', status: 401)`.
  - **Login:** `POST {url}/auth/v1/token?grant_type=password` com `{"email","password"}`. A renovação usa `grant_type=refresh_token` com `{"refresh_token"}`. O erro `invalid_grant` vira `usuario_ou_senha`.
  - **Função:** `POST {url}/functions/v1/omnia-admin`. O corpo de erro `{"erro":"<codigo>"}` vira `OmniaRedeErro(codigo)`.

- [ ] **Step 1: Escrever os testes**, com `MockClient` de `package:http/testing.dart`, que grava cada requisição:
  - `meuEstado`: confere a URL `.../rest/v1/rpc/omnia_meu_estado`, o cabeçalho `apikey`, o `Authorization: Bearer <anon>` e o corpo `{'p_token': 't', 'p_rustdesk_id': '1'}`, e devolve o `EstadoAparelho`.
  - `registrar` com resposta `"ja_registrado"` (texto JSON) → devolve `'ja_registrado'`.
  - Erro 400 `{"message":"convite_pendente","code":"P0001"}` em `convidar` → lança `OmniaRedeErro` com `codigo == 'convite_pendente'`.
  - Uma exceção do `MockClient` (`http.ClientException`) → `OmniaRedeErro('sem_contato')`.
  - `entrar` → manda o e-mail `emailSintetico(usuario, redeId)` e devolve a `SessaoMaster` com `expiraEm ≈ agora + expires_in`. Uma resposta 400 `{"error":"invalid_grant"}` → `usuario_ou_senha`.
  - `painel` → usa `Authorization: Bearer <accessToken>`. Um 401 → `codigo 'sessao_expirada'`.
  - `criarRede` → `.../functions/v1/omnia-admin` com `acao: 'criar_rede'`. Um 400 `{"erro":"rede_ja_existe"}` → `codigo 'rede_ja_existe'`.
  - Nenhum teste ou mensagem inclui a senha no texto do erro: `toString()` do `OmniaRedeErro` não contém `'Omnia2026'`.

- [ ] **Step 2: Rodar e ver falhar**

  Run: `flutter test test/omnia_rede_api_test.dart`
  Expected: FAIL, porque `lib/omnia/rede/api.dart` ainda não existe.

- [ ] **Step 3: Implementar `api.dart`.**

- [ ] **Step 4: Rodar e ver passar**

  Run: `flutter test test/omnia_rede_api_test.dart`
  Expected: PASS.

- [ ] **Step 5: Commit**

  ```bash
  git add flutter/lib/omnia/rede/api.dart flutter/test/omnia_rede_api_test.dart
  git commit -m "feat(omnia): cliente HTTP do cadastro da rede com testes"
  ```

### Task 6: Controlador da rede (estado, laço de 30 s, sessão do master)

**Files:**
- Create: `flutter/lib/omnia/rede/controlador.dart`
- Test: `flutter/test/omnia_rede_controlador_test.dart`

**Interfaces:**
- Consumes: `OmniaRedeApi` (Task 5), `gerarToken` (Task 4).
- Produces: `enum FaseRede { naoConfigurado, carregando, semContato, jaRegistrado, semRede, naRede }` e `class OmniaRede extends ChangeNotifier`. O construtor é:

  ```dart
  OmniaRede({
    OmniaRedeApi? api,
    required Future<String> Function() lerToken,
    required Future<void> Function(String) gravarToken,
    required String Function() meuRustdeskId,
    required String nomeOriginal,
    required String tipo,
    required Future<String> Function() lerRefreshMaster,
    required Future<void> Function(String?) gravarRefreshMaster,
    Duration intervalo = const Duration(seconds: 30),
  })
  ```

  Membros:
  - estado: `FaseRede fase`, `EstadoAparelho? estado`, `SessaoMaster? master`, `Painel? painel`, `String? aviso`, `bool ocupado`;
  - `Future<void> iniciar()`: lê ou gera e grava o token, registra, atualiza, inicia o `Timer.periodic` e tenta renovar o master pelo refresh guardado;
  - `Future<void> atualizar()`;
  - `Future<String?> responder(Convite c, bool aceitar)`, que devolve `null` ou a mensagem;
  - `Future<String?> criarRede({nomeRede, usuario, nome, senha, required bool lembrar})`, que depois do sucesso já entra como master;
  - `Future<String?> entrarMaster(String usuario, String senha, {required bool lembrar})`;
  - `Future<void> sairMaster()`;
  - `Future<void> atualizarPainel()`;
  - `Future<String?> convidar(String rustdeskId, {String? membroId, required bool compartilhaPastas})`;
  - `cancelarConvite`, `renomear`, `liberarId`, `removerAparelho`, `criarUsuario`, `editarMembro`, `trocarSenha` e `desativarMembro`, todos `Future<String?>`;
  - `SituacaoConvidar situacao(String rustdeskId)`, que é `podeConvidar` sem painel;
  - `void parar()`.
- Regras:
  - `api == null` → `naoConfigurado`.
  - `registrar == 'ja_registrado'` → `jaRegistrado`.
  - `OmniaRedeErro('sem_contato')` → `semContato`, guardando o último `estado`.
  - Uma chamada do master que volta `sessao_expirada` renova uma vez e repete. Se a renovação falhar, `master = null`, `painel = null` e `aviso = 'Entre de novo como master.'`.
  - Só um `atualizar` por vez: a chamada seguinte espera ou é ignorada enquanto `_atualizando`.

- [ ] **Step 1: Escrever os testes**, com um `OmniaRedeApi` falso (subclasse que sobrescreve os métodos) e `fakeAsync` onde houver timer:
  - `iniciar sem token gera, grava e registra`: `gravarToken` chamado com 43 caracteres, `registrar` chamado com ele, e `fase == semRede` quando o estado vem sem rede.
  - `já registrado com outra chave` → `fase == jaRegistrado`.
  - `OmniaRede: falha de rede vira semContato e se recupera`: o primeiro `meuEstado` lança `sem_contato` e o seguinte responde; depois de 30 s em `fakeAsync`, `fase == naRede`.
  - `responder aceitar atualiza para naRede e limpa o convite`.
  - `OmniaRede: 401 renova a sessão e repete uma vez`: `painel` lança `sessao_expirada` uma vez, `renovar` devolve uma nova sessão e o painel é carregado; `renovar` foi chamado uma vez.
  - `renovação falhou derruba o master com aviso`.
  - `entrarMaster com lembrar grava o refresh; sem lembrar grava null`.
  - `api null` → `fase == naoConfigurado` e nenhum timer.
  - `situacao` sem painel → `podeConvidar`.

- [ ] **Step 2: Rodar e ver falhar**

  Run: `flutter test test/omnia_rede_controlador_test.dart`
  Expected: FAIL, porque o arquivo ainda não existe.

- [ ] **Step 3: Implementar `controlador.dart`.**

- [ ] **Step 4: Rodar e ver passar**

  Run: `flutter test test/omnia_rede_controlador_test.dart`
  Expected: PASS.

- [ ] **Step 5: Commit**

  ```bash
  git add flutter/lib/omnia/rede/controlador.dart flutter/test/omnia_rede_controlador_test.dart
  git commit -m "feat(omnia): controlador da rede (laço de 30 s, convite e sessão do master) com testes"
  ```

### Task 7: Telas da rede (widgets puros)

**Files:**
- Create: `flutter/lib/omnia/rede/widgets.dart`
- Test: `flutter/test/omnia_rede_widgets_test.dart`

**Interfaces:**
- Consumes: os modelos e as regras (Task 4), `FaseRede` (Task 6) e `OmniaPalette`.
- Produces (sem `bind`):
  - `ConviteBanner({required List<Convite> convites, required void Function(Convite c, bool aceitar) onResponder, bool ocupado = false})`. Texto: "<convidadoPor> convidou este computador para a rede <redeNome>, entrando como <usuario>". Sem pessoa: "...para a rede <redeNome>". Botões **Aceitar** e **Recusar**.
  - `RedeCard({required FaseRede fase, EstadoAparelho? estado, required bool masterLogado, VoidCallback? onCriarRede, VoidCallback? onEntrarMaster, VoidCallback? onPessoas, VoidCallback? onSairMaster})`. Um callback `null` esconde o botão dele, que é como o Android mostra só os estados. Textos por fase:
    - `naoConfigurado` → `SizedBox.shrink()`;
    - `carregando` → "Verificando a rede...";
    - `semContato` → "Sem contato com o cadastro da rede";
    - `jaRegistrado` → "Este computador já está registrado com outra chave. Peça ao master para liberar.";
    - `semRede` → **Criar rede intranet** e "Para entrar numa rede que já existe, peça um convite ao master";
    - `naRede` → "Rede <nome>" e "Você entrou como <usuario>" (ou "Computador sem pessoa"). Para o master: **Pessoas e computadores** e **Sair do modo master**, ou **Entrar como master** se ele não está logado.
  - `ConvidarFormulario({required String nomeComputador, required String rustdeskId, required List<Membro> membros, DispositivoRede? servidorAtual, required void Function(String? membroId, bool compartilhaPastas) onEnviar, required VoidCallback onCancelar})`. "Entra como" lista os membros ativos e "Sem pessoa"; o padrão é "Sem pessoa". "Compartilha as pastas da rede" vem desmarcado. Com `servidorAtual != null`, a dica "Hoje quem compartilha é <nome>. Tire a marca dele antes." aparece e a opção fica travada.
  - `SeloNaRede()`, o texto "Na rede" num selo `okSoft`/`ok`.

- [ ] **Step 1: Escrever os testes de widget** (com `MaterialApp` claro, como em `omnia_widgets_test.dart`):
  - O banner mostra o texto com "entrando como joao", e o toque em **Aceitar** chama `onResponder(c, true)`.
  - Com `ocupado: true`, os dois botões ficam desabilitados.
  - `RedeCard` em `naoConfigurado` não desenha nada; `find.byType(Text)` dá zero.
  - `RedeCard` em `semRede` mostra **Criar rede intranet**, e o toque chama `onCriarRede`.
  - `RedeCard` em `naRede` com `nivel master` e `masterLogado false` mostra **Entrar como master**; com `masterLogado true`, mostra **Pessoas e computadores**.
  - `RedeCard` em `semContato` mostra "Sem contato com o cadastro da rede".
  - `ConvidarFormulario` mostra "Sem pessoa" por padrão. Escolher "joao" e tocar em **Enviar convite** chama `onEnviar('id-joao', false)`.
  - `ConvidarFormulario` com `servidorAtual` mostra a dica e não deixa marcar "Compartilha as pastas da rede".

- [ ] **Step 2: Rodar e ver falhar**

  Run: `flutter test test/omnia_rede_widgets_test.dart`
  Expected: FAIL, porque o arquivo ainda não existe.

- [ ] **Step 3: Implementar `widgets.dart`**, no estilo dos cartões atuais (`panel`, `line`, raio 10, botões do tema) e com textos do jeito que estão acima.

- [ ] **Step 4: Rodar e ver passar**

  Run: `flutter test test/omnia_rede_widgets_test.dart`
  Expected: PASS.

- [ ] **Step 5: Commit**

  ```bash
  git add flutter/lib/omnia/rede/widgets.dart flutter/test/omnia_rede_widgets_test.dart
  git commit -m "feat(omnia): telas da rede (banner do convite, cartão da rede, formulário do convite) com testes"
  ```

### Task 8: Ligar no app (cola, Início, lista, menu, Pessoas, Android)

**Files:**
- Create: `flutter/lib/omnia/rede/config.dart`, `flutter/lib/omnia/rede/rede_app.dart`, `flutter/lib/omnia/rede/dialogos.dart` e `flutter/lib/omnia/desktop/pessoas_page.dart`
- Modify: `flutter/lib/omnia/desktop/inicio_page.dart`, `flutter/lib/omnia/desktop/quick_connect.dart`, `flutter/lib/common/widgets/peer_card.dart:576-602`, `flutter/lib/desktop/pages/desktop_home_page.dart:64-121` e `flutter/lib/mobile/pages/connection_page.dart`

**Interfaces:**
- Consumes: as Tasks 4 a 7.
- Produces:
  - `config.dart`: `const String kOmniaSupabaseUrl` e `const String kOmniaSupabaseAnonKey`, os dois vazios até o Breno passar os valores. Com URL vazia, `OmniaRedeApp.api` é `null`.
  - `rede_app.dart`: `class OmniaRedeApp { static final OmniaRede rede; static Future<void> iniciar(); }`. O token é a opção `omnia-token`, lida e gravada com `bind.mainGetOption`/`bind.mainSetOption`. O refresh do master é a opção local `omnia-master-refresh` (`bind.mainGetLocalOption`/`mainSetLocalOption`). O `meuRustdeskId` vem de `bind.mainGetMyId()`, o `nomeOriginal` de `Platform.localHostname`, e o `tipo` é `windows` ou `android`.
  - `dialogos.dart`: `abrirCriarRede()`, `abrirEntrarMaster()`, `abrirConvidar(String rustdeskId, String nome)`, `abrirNovoUsuario()`, `abrirEditarUsuario(Membro m)`, `abrirTrocarSenha(Membro m)` e `abrirRenomear(DispositivoRede d)`. Todos usam `gFFI.dialogManager.show` e `CustomAlertDialog`, no modelo de `omnia/access_password.dart`. Os campos de senha usam `obscureText`, e os controladores são descartados ao fechar.

- [ ] **Step 1: Cola e Início**
  - `OmniaRedeApp.iniciar()` é chamado uma vez, no `initState` do `OmniaInicioPage` (que vira `StatefulWidget`) e no Início do Android.
  - O Início mostra, nesta ordem: o banner do sistema, o `ConviteBanner` (se houver convites), o `OmniaServerCard`, o `RedeCard` e o `OmniaQuickConnect`.
  - Os widgets escutam `OmniaRedeApp.rede` com `ListenableBuilder`.

- [ ] **Step 2: Convidar pela lista**
  - Em `_PeerTile` (`quick_connect.dart`), um `IconButton` pequeno (`Icons.person_add_alt_1`, tooltip "Convidar para a rede") aparece quando `rede.master != null` e `situacao(id) == podeConvidar`.
  - Com `naRede`, aparece o `SeloNaRede`; com `pendente`, o texto "Convite enviado".
  - Em `peer_card.dart`, `_buildConnectionMenuItems` ganha, no Windows e com o master logado, o item "Convidar para a rede", que chama `abrirConvidar(peer.id, alias ou hostname ou id)`.

- [ ] **Step 3: Pessoas e computadores**
  - `pessoas_page.dart` tem três seções:
    - **Usuários**: novo, editar (nome e nível), trocar senha e desativar;
    - **Computadores da rede**: nome mostrado, ID, usuário, "Compartilha as pastas", "Visto às HH:mm" de `visto_em` e as ações Renomear, Remover da rede e Liberar este ID;
    - **Convites**: os pendentes, com "Aguardando o computador abrir o OMNIA" quando `destinoRegistrado == false` e a ação Cancelar.
  - A página chama `atualizarPainel()` ao abrir e a cada 20 s.
  - No `desktop_home_page.dart`, o menu ganha o item **Pessoas** antes de Configurações, só para o master logado. O `_onRail` passa a reconhecer Configurações pelo próprio item, e não pelo índice 3.

- [ ] **Step 4: Android**
  - Em `mobile/pages/connection_page.dart`, o `ConviteBanner` e o `RedeCard` aparecem abaixo do `OmniaServerCard`.
  - Lá o `RedeCard` mostra só os estados, sem os botões do master: os callbacks do master viram `null`, o que esconde os botões.

- [ ] **Step 5: Conferir**

  Run: `flutter test test/omnia_palette_test.dart test/omnia_widgets_test.dart test/omnia_intranet_state_test.dart test/omnia_access_password_test.dart test/omnia_rede_modelos_test.dart test/omnia_rede_api_test.dart test/omnia_rede_controlador_test.dart test/omnia_rede_widgets_test.dart`
  Expected: PASS em todos.

  Run: `dart analyze lib/omnia lib/common/widgets/peer_card.dart lib/desktop/pages/desktop_home_page.dart lib/mobile/pages/connection_page.dart`
  Expected: nenhum `error` e nenhum `warning` novo. O aviso antigo de `dart:math` em `common.dart` não conta.

- [ ] **Step 6: Commit**

  ```bash
  git add flutter/lib/omnia flutter/lib/common/widgets/peer_card.dart flutter/lib/desktop/pages/desktop_home_page.dart flutter/lib/mobile/pages/connection_page.dart
  git commit -m "feat(omnia): rede intranet no app (criar rede, convidar pela lista, aceitar, pessoas e computadores)"
  ```

### Task 9: Valores do Supabase, compilação e primeiro uso

**Files:**
- Modify: `flutter/lib/omnia/rede/config.dart`

**Interfaces:**
- Consumes: a URL e a chave `anon` que o Breno passa no chat, e o SQL e a função que o Breno publicou pelo `LEIA-ME.md`.

- [ ] **Step 1:** Com a URL e a chave `anon` do Breno, preencher `config.dart`. Antes de compilar, conferir o cadastro sem gravar nada:

  Run (PowerShell): `Invoke-RestMethod -Method Post -Uri "$url/rest/v1/rpc/omnia_meu_estado" -Headers @{apikey=$anon; Authorization="Bearer $anon"} -ContentType 'application/json' -Body '{"p_token":"x","p_rustdesk_id":"0"}'`
  Expected: `registrado : False`.

- [ ] **Step 2:** Commit, push para `omnia`, e confirmar pela API que a rodada foi criada (memória do bloqueio do fork). Acompanhar até `completed success` e conferir os arquivos novos no release `omnia`.

  ```bash
  git add flutter/lib/omnia/rede/config.dart
  git commit -m "feat(omnia): liga o app ao cadastro da rede no Supabase"
  git push origin omnia
  ```

- [ ] **Step 3: Primeiro uso, pelo Breno**
  1. Instalar.
  2. **Criar rede intranet**: o Breno digita o nome, o usuário e a senha.
  3. **Pessoas e computadores**, **Novo usuário**.
  4. No Início, **Convidar** o servidor com "Compartilha as pastas da rede".
  5. No servidor, **Aceitar**.

  Expected: o servidor aparece em Computadores da rede com "Compartilha as pastas", e o banner some no servidor.
