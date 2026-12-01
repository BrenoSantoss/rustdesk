# OMNIA: rede intranet com convite pela lista de computadores

Data: 01/12/2026. Base: branch `omnia`, commit bd6634646.
Revisa a fase 2 de `2026-11-30-omnia-rede-e-interface-design.md` (o "projeto de 30/11"). O que este documento não muda continua valendo como está lá: níveis e permissões, travas, presença, histórico, login com "lembrar", regras de segredo e o que seria um fracasso.

## Resumo

O Breno cria a **rede intranet** no próprio computador e vira o master. O master não precisa ser o servidor.

O master cria os usuários da rede. Depois ele convida os computadores que já aparecem em "Acessar outro computador": escolhe o computador e com qual usuário ele entra. No outro computador, a pessoa só clica em **Aceitar**.

O servidor da empresa também é convidado, sem pessoa, e marcado como **o computador que compartilha as pastas da rede**. Todo computador que entra na rede recebe sozinho as pastas desse servidor, sem ninguém configurar ID, IP ou pastas à mão. As pastas são só as do servidor; os outros PCs não compartilham nada.

## Por que muda

- No projeto de 30/11, a entrada era: o master gera um link, a pessoa clica, o pedido chega, o master aprova e passa usuário e senha, e a pessoa digita.
- O Breno quer menos passos: convidar direto da lista de computadores e o outro lado só aceitar.
- Hoje cada PC precisa ser configurado à mão na engrenagem do cartão do servidor (ID, IP, pastas). Entrar na rede passa a fazer isso.

## Objetivos

1. **Criar a rede** no cartão do Início: nome da rede, usuário e senha do master. O computador de onde ela foi criada entra como aparelho do master.
2. **Usuários:** o master cria, edita e desativa usuários (usuário, nome, senha, nível). Os níveis e permissões são os do projeto de 30/11.
3. **Convidar pela lista:** cada computador de "Acessar outro computador" e da tela Computadores que ainda não está na rede ganha **Convidar**. No convite, o master escolhe:
   - com qual usuário o computador entra, ou "sem pessoa";
   - se este computador **compartilha as pastas da rede** (só um por rede).
4. **Aceitar:** no computador convidado, aparece "breno convidou este computador para a rede GS, entrando como joao", com **Aceitar** e **Recusar**. Aceitando, ele entra na rede logado com aquele usuário, sem digitar nada.
5. **Pastas sozinhas:** todo computador da rede recebe o ID e o IP do servidor das pastas, a lista de pastas e a senha do túnel, e liga as pastas como hoje (na empresa pela rede local, fora dela pelo túnel).
6. **Lista de computadores da rede:** quem está na rede aparece com o selo "Na rede", o apelido dado pelo master e a pessoa que usa. Renomear, situação ao vivo e histórico seguem o projeto de 30/11.

## Fora do escopo

- Pastas dos outros PCs da rede. Só o servidor compartilha.
- Convite por link e a página no GitHub Pages: saem do projeto. Não precisa mais do OK para publicar página nenhuma.
- Mais de uma rede, ou um computador em duas redes.
- Corrigir a estabilidade do túnel das pastas (o "erro 67"). É pré-requisito, mas tem investigação própria (veja "Pré-requisito").

## O que seria um fracasso, mesmo funcionando

- Para entrar na rede, a pessoa precisa fazer algo além de clicar em **Aceitar**.
- Alguém que não é o computador convidado consegue aceitar o convite, só por saber o ID dele.
- Quem recebe as pastas consegue ver a tela do servidor com a senha do túnel.
- Os itens de fracasso do projeto de 30/11 continuam valendo.

## Caminho escolhido

| Caminho | A favor | Contra | Situação |
|---|---|---|---|
| **1. Cadastro na nuvem (Supabase)** | Convite para computador desligado. Lista central. Mudar um usuário vale em todos os PCs. Não depende do PC do master ligado. | O Breno cria um projeto novo no Supabase e cola o SQL. | **Escolhido pelo Breno em 01/12** |
| 2. Pelo próprio OMNIA, sem nuvem | Não depende de serviço de fora. | Só convida computador ligado e acessível. Sem lista com o PC do master desligado. Mudar usuário exige reconectar em cada PC. | Recusado |
| 3. Cadastro no servidor da empresa | Tudo dentro da empresa. | Abre porta no roteador e expõe o servidor. Com ele desligado, ninguém entra. | Recusado (já em 30/11) |

## Como funciona

### O aparelho se registra (a prova de que é ele)

- Na primeira vez que a versão nova do OMNIA abre, ele gera um **token** aleatório, guarda na configuração do serviço com `bind.mainSetOption` (chave `omnia-token`) e chama `omnia_registrar_aparelho(rustdesk_id, nome_original, tipo, token_hash)`. *(decisão minha)*
- O cadastro guarda o `rustdesk_id` com o `sha256` do token. O primeiro que registrar um ID fica dono dele.
- Se o ID já tem dono com outro token, a RPC responde `ja_registrado`. O app mostra "Este computador já está registrado com outra chave. Peça ao master para liberar." O master tem **Liberar este ID** na lista de computadores, para o caso de um PC formatado.
- O token sobrevive a desinstalar e instalar de novo, porque a configuração do serviço não é apagada.
- Limitação conhecida: quem souber o ID de um computador pode registrá-lo antes que ele abra a versão nova. O computador verdadeiro avisa "já registrado", e o master libera o ID. O convite continua seguro, porque quem registrou não está na rede e não recebe convite sem o master convidar aquele ID.
- Isso fecha a falha de aceitar o convite no lugar de outro computador: os convites de um ID só são lidos e aceitos com o token dele.

### Dados (Supabase, esquema `omnia`)

Muda em relação ao projeto de 30/11:

- **Novo:** `aparelhos_registrados`: `rustdesk_id` (chave), `token_hash`, `nome_original`, `tipo`, `registrado_em`, `visto_em`. Existe antes de o aparelho entrar em qualquer rede.
- **`convites` muda:** `id`, `rede_id`, `rustdesk_id_destino`, `membro_id` (vazio = sem pessoa), `compartilha_pastas` (bool), `criado_por`, `criado_em`, `expira_em` (7 dias), `situacao` (`pendente`, `aceito`, `recusado`, `cancelado` ou `expirado`), `decidido_em`.
  - Só um convite `pendente` por computador e rede.
  - Só um computador com `compartilha_pastas` aceito por rede; convidar outro com essa marca pede para tirar a marca do atual. *(decisão minha)*
- **Sai:** `pedidos_entrada`.
- **`dispositivos`** ganha `compartilha_pastas` (bool). O `token_hash` passa a vir do registro.
- **`segredos_servidor`** continua, mas o `rustdesk_id_servidor` vem do aparelho com `compartilha_pastas`. Ganha `pastas` editável pelo master (padrão `Documentos=A:`), na tela da rede.

RLS: igual ao projeto de 30/11. `aparelhos_registrados` não é lido por ninguém pela API; só pelas RPCs.

### RPCs e função

**Função `omnia-admin`** (chave de serviço; toda ação confere se quem chama é o master da rede):
- `criar_rede`: cria a rede, o master (usuário e senha que o Breno digita) e liga o aparelho de onde foi chamada, que precisa estar registrado.
- `criar_usuario`, `editar_usuario`, `trocar_senha`, `desativar_membro`.
- `convidar(rustdesk_id, membro_id ou vazio, compartilha_pastas)`: cria o convite. Recusa se o computador já está na rede ou já tem convite pendente.
- `cancelar_convite`, `liberar_id`, `remover_aparelho`, `definir_pastas`.

**RPCs `security definer`, com o token do aparelho como credencial** (sem login):
- `omnia_registrar_aparelho(rustdesk_id, nome_original, tipo, token_hash)`.
- `omnia_meus_convites(token, rustdesk_id)`: devolve os convites pendentes desse computador, com o nome da rede, quem convidou e o usuário.
- `omnia_responder_convite(token, rustdesk_id, convite_id, aceitar)`:
  - aceitando, cria ou atualiza `dispositivos` com `membro_id` e `compartilha_pastas`, grava o evento `entrou_na_rede` e devolve a rede, o usuário e um **refresh token** da sessão desse usuário, para o app ficar logado como se a pessoa tivesse marcado "lembrar";
  - recusando, grava `recusado`.
- `omnia_dados_pastas(token)`: devolve o ID e o IP do servidor das pastas, as `pastas` e o `h1` da senha do túnel, se o aparelho está na rede e o usuário tem a permissão "pastas" (ou é "sem pessoa").
- `omnia_definir_tunel(token, h1, ip_lan)`: só para o aparelho com `compartilha_pastas`.
- `omnia_presenca`: como no projeto de 30/11.

O refresh token no aceite é como o "só aceitar" vira login sem digitar nada. A função gera a sessão com a chave de serviço, porque o app não conhece a senha do usuário. *(decisão minha; quem constrói confere se o Supabase Auth gera sessão para um usuário pela chave de serviço sem a senha, e, se não gerar, usa um token próprio do OMNIA guardado como hash no banco)*

### Telas

- **Cartão do Início (sem rede):** abaixo do cartão do servidor, um cartão **Rede intranet** com "Criar rede intranet" e o texto "Para entrar numa rede que já existe, peça um convite ao master".
- **Só entra quem foi convidado.** Usuário e senha servem para trocar quem usa um computador que já está na rede (fase 3, "sair da conta") e para o master entrar como master num computador da rede e gerenciar dali. Ninguém liga um computador à rede só com usuário e senha. *(decisão minha)*
- **Criar rede:** nome da rede, usuário do master, senha e repetição.
- **Usuários:** no menu, item **Pessoas** (como no projeto de 30/11), com "Novo usuário".
- **Convidar:** botão nas peças de "Acessar outro computador" e na tela Computadores. Abre: "Convidar <nome> para a rede <rede>", "Entra como" (lista de usuários e "Sem pessoa") e "Compartilha as pastas da rede". Computador sem a versão nova ou ainda não registrado: o convite fica "Aguardando o computador abrir o OMNIA".
- **No convidado:** um aviso no topo do Início com **Aceitar** e **Recusar**. O app confere os convites ao abrir e a cada 30 segundos enquanto está aberto. *(decisão minha: a interface confere; o serviço em Rust só faz presença)*
- **Na rede:** o cartão do servidor mostra o nome da rede e liga as pastas sozinho. A engrenagem do servidor fica só para o master.
- Paleta A e o resto do estilo atual.

### Pastas pela rede

1. O master convida o servidor com "Compartilha as pastas da rede", e o servidor aceita (alguém clica no servidor, ou o master pelo acesso remoto).
2. O serviço em Rust do servidor vê `compartilha_pastas` no sinal de presença, gera a senha do túnel, guarda o hash e publica o `h1` e o IP da rede local com `omnia_definir_tunel`.
3. Cada computador da rede chama `omnia_dados_pastas` ao entrar e ao abrir o app, grava ID, IP e pastas nas opções locais de hoje (`omnia-server-id`, `omnia-server-lan-ip`, `omnia-shares`) e grava o `h1` como senha lembrada do servidor. Precisa de uma função nova em Rust para gravar o `h1` como senha lembrada de um ID.
4. O túnel só abre a porta 445 do servidor com essa senha (regra em `src/server/connection.rs`, como no projeto de 30/11). Ela não mostra a tela do servidor.
5. O login do Windows da pasta continua no Gerenciador de Credenciais de cada PC, digitado uma vez, como hoje.

### Pré-requisito: o túnel das pastas

- Em 01/12, fora da empresa, o túnel abriu a porta 44445 neste PC, mas a conexão com o servidor parou no "punch" pelo servidor de encontro público e nunca completou. O Windows devolveu o erro 67.
- Um minuto antes, a tela do servidor conectou normalmente. O servidor ainda rodava a versão antiga, sem instalar. O endereço de internet do servidor também mudou entre 08:54 e 10:27.
- Antes de construir a parte das pastas, instalar a versão nova no servidor, repetir o teste e, se falhar, ler o registro do OMNIA do servidor.
- O servidor de encontro público fica em Nova York. Um servidor de encontro próprio no Brasil é o próximo passo de estabilidade, fora deste projeto.

## Fases

1. **2a. Rede e convite.**
   - SQL e a função `omnia-admin` no Supabase.
   - Registro do aparelho, criar a rede, usuários, convidar pela lista, aceitar ou recusar, selo "Na rede" e a tela Pessoas.
   - Só na interface (Flutter e HTTP). Sem mudança em Rust, o que deixa a compilação com menos risco.
   - Os níveis já são gravados, mas o que cada nível vê e faz só passa a valer na fase 3.
   - A lista mostra "Visto às 10:42" pelo último contato do app aberto (registro e conferência de convites). A situação ao vivo, mesmo com a janela fechada, vem na 2b.
2. **2b. Pastas pela rede e presença.**
   - Senha só do túnel no servidor (Rust), `omnia_definir_tunel`, `omnia_dados_pastas` e pastas configuradas sozinhas.
   - Presença pelo serviço em Rust, `pg_cron` e o histórico.
   - Depende do pré-requisito do túnel.
3. **3. Travas.** Como no projeto de 30/11.

## O que precisa do Breno

- Criar um projeto novo no Supabase, separado da escala, e passar o endereço (URL) e a chave pública (`anon`).
- Colar os arquivos SQL e publicar a função no painel. O agente prepara tudo.
- No app, criar a rede e digitar a senha do master.
- Instalar a versão nova no servidor (para o pré-requisito do túnel) e nos outros computadores.

## Decisões minhas, para o Breno conferir

- O aparelho prova quem é com um token gerado por ele mesmo, registrado na primeira vez que abre a versão nova. O primeiro registro de um ID vale, e o master libera um ID quando um PC é formatado.
- O convite vale 7 dias, e só existe um pendente por computador.
- Só um computador compartilha as pastas por rede.
- O convidado confere os convites ao abrir o app e a cada 30 segundos com ele aberto.
- Ao aceitar, o computador fica logado com o usuário escolhido, como se a pessoa tivesse marcado "lembrar".
- A fase 2a não mexe em Rust; senha do túnel, pastas automáticas e presença vão para a 2b.
- Só computador convidado entra na rede; usuário e senha não ligam um computador novo.
- Na 2a os níveis ficam gravados e as travas esperam a fase 3; a lista mostra "visto às" pelo app aberto.
- Sai o convite por link e a página no GitHub Pages.

## Deixado para quem constrói

- Os nomes dos arquivos novos (sugestão: `flutter/lib/omnia/rede/` com `api.dart`, `registro.dart`, `convites.dart` e as páginas; `supabase/omnia/NN-*.sql`).
- O formato das respostas das RPCs e das mensagens de erro, no tom do app: direto, dizendo o que fazer.
- Conferir no Supabase Auth como gerar a sessão do usuário no aceite (ver "RPCs e função").
- Os testes: SQL de conferência no fim de cada arquivo; testes de unidade em Dart para as regras do convite (quem pode convidar, um pendente por computador, um servidor das pastas por rede) e para o estado das telas.
