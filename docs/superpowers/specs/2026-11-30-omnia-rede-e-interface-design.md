# OMNIA: interface nova, rede da empresa, pessoas e permissões

Data: 30/11/2026. Base: branch `omnia` do fork `BrenoSantoss/rustdesk`, commit 736acb249.
Prévias aprovadas: `C:\Users\Admin\Projetos\GuardService\.superpowers\brainstorm\348-1796072612\content\` (`layout.html`, `paletas.html`, `rede.html`).

## Resumo

O OMNIA ganha uma interface nova e passa a ter uma **rede da empresa** com dono. O dono é o Breno, o master. Os computadores e celulares entram nessa rede por convite. O master aprova cada um e cria um usuário e uma senha para cada pessoa.

No app, o master:
- vê todos os computadores e renomeia cada um;
- sabe quem está conectado agora, com os horários de entrada e saída de cada computador e de cada pessoa;
- define, por pessoa, o que ela pode fazer.

Uma pessoa com nível "Usuário" só abre as pastas da empresa. Ela não vê os outros computadores e não consegue se desconectar, sair da conta, mudar as configurações nem desinstalar o OMNIA. Para liberar alguma dessas coisas no próprio computador da pessoa, o master digita o usuário e a senha dele ali mesmo.

Tudo isso fica guardado num **cadastro central na nuvem**, um projeto novo no Supabase do Breno. As pastas continuam vindo do servidor da empresa, como hoje.

## Por que

- Hoje o Breno usa Tailscale e AnyDesk. O OMNIA já junta os dois, mas não tem organização: os computadores não têm nome, não há histórico e qualquer pessoa mexe nas configurações e derruba a conexão.
- O Breno é o TI da empresa. As travas existem para que usuários comuns não desfaçam a configuração e gerem trabalho para ele.
- A interface atual é a do RustDesk, com pouco contraste e com textos que não servem para a empresa. O app precisa ter cara de produto próprio e profissional.

## Objetivos

1. **Interface nova.**
   - Layout A: menu à esquerda e o servidor em destaque no topo.
   - Paleta 4: claro, com marinho e dourado.
   - Vale para Windows e Android.
2. **O Fortes sai do app.** A única pasta passa a ser Documentos, em A:.
3. **Rede com master.**
   - Criar a rede.
   - Convidar por link, que abre o app já na rede.
   - O pedido de entrada chega para o master aprovar.
   - O master cria o usuário e a senha da pessoa e escolhe o nível dela.
   - A pessoa entra uma vez, marca "lembrar", e depois entra sozinha.
4. **Computadores.**
   - Lista com o nome dado pelo master, o nome original do Windows ou do aparelho, e a pessoa que usa.
   - Renomear direto na lista.
   - Situação ao vivo: conectado desde que horas, ou desde quando saiu.
   - Histórico de entradas e saídas de cada computador e de cada pessoa.
5. **Pessoas e permissões.**
   - Três níveis: Master, Técnico e Usuário. Cada nível liga as permissões certas, e o master ajusta uma por uma.
   - As permissões são:
     - acessar as pastas;
     - ver os outros computadores;
     - acessar os outros computadores;
     - desconectar da rede;
     - sair da própria conta;
     - mudar as configurações.
   - Desinstalar o OMNIA fica sempre só com o master.
6. **Travas que funcionam de verdade.**
   - Uma pessoa sem permissão não vê nem acessa os outros computadores.
   - Ela também não usa a senha do servidor para ver a tela dele. Essa falha existe hoje e é corrigida aqui.

## Fora do escopo (por agora)

- O registro de quem acessou qual computador e quando. Fica para depois.
- Mais de uma rede por master, ou um computador em duas redes.
- Painel web de administração. Tudo é feito pelo app.
- Assinatura digital do instalador. O Controle Inteligente de Aplicativos continua barrando o OMNIA nos PCs em que estiver ligado.
- iPhone, Mac e Linux.
- Redesenhar a janela de controle remoto e a de transferência de arquivos. Elas só herdam as cores novas.

## O que seria um fracasso, mesmo funcionando

- Um funcionário consegue desfazer a configuração ou se desconectar sem a senha do master.
- O app mostra um computador como "conectado" quando ele está desligado, ou o contrário, com mais de 2 minutos de atraso.
- Para entrar na rede, a pessoa precisa de algo além de clicar no link e digitar o usuário e a senha.
- Senhas aparecem em texto aberto no banco, em log ou em arquivo de configuração.
- Os computadores param de funcionar entre si quando a nuvem está fora do ar. O acesso remoto e as pastas da empresa precisam continuar funcionando sem o cadastro; só a lista, o histórico e as permissões novas ficam paradas.

## Restrições

- **Licença:** o RustDesk é AGPL-3.0. O código do fork continua público. O crédito ao RustDesk e a licença continuam na tela "Sobre". Sai só a faixa "Desenvolvido por RustDesk" do topo da tela inicial.
- **Compilação:** só no GitHub Actions (`omnia-build.yml`), cerca de 1 hora por rodada. Neste PC dá para rodar `dart analyze` (Flutter 3.24.5 em `C:\Users\Admin\Projetos\_ferramentas\flutter`) e `cargo check`, mas não dá para gerar o instalador.
- **Testes:** o agente não consegue abrir o OMNIA neste PC, porque o classificador de permissões bloqueia. Quem testa é o Breno, nos computadores dele.
- **Pastas de fora da empresa:** pelo túnel, exigem Windows 11 24H2 ou mais novo.
- **Plano grátis do Supabase:** 500 MB de banco, e o projeto pausa depois de 7 dias sem uso. Os sinais de presença dos computadores mantêm o projeto ativo. O histórico guarda 90 dias.
- **Segredos:**
  - senhas nunca ficam gravadas em texto;
  - o agente não digita nem cria senhas: quem digita é o Breno, no app;
  - a chave pública do Supabase (`anon`) pode ir no app;
  - a chave de serviço fica só dentro da função do Supabase.
- **Contas da empresa:** o servidor (`svc-servidor`) continua sendo o dono das pastas. As credenciais do Windows para `\\servidor\Documentos` continuam no Gerenciador de Credenciais de cada PC, como hoje.

## Caminhos considerados

| Caminho | A favor | Contra | Situação |
|---|---|---|---|
| **1. Cadastro no Supabase, tudo sob medida no OMNIA** | Sempre no ar e acessível de qualquer lugar, sem abrir porta no roteador. O Breno já usa Supabase. As telas ficam iguais às prévias. Dá para corrigir a falha da senha do servidor. | É o que dá mais trabalho. Nomes, IDs e horários ficam num serviço de fora (os arquivos não). | **Escolhido pelo Breno** |
| 2. Servidor aberto feito para o RustDesk (rustdesk-api), no servidor da empresa | O cliente já conversa com ele (login, lista de dispositivos, registro de conexões). Vem com painel web. | Exige abrir porta no roteador e expor o servidor na internet. Com o servidor desligado, ninguém entra nem vê a lista. Convite, níveis e as telas continuariam sob medida. | Recusado |
| 3. RustDesk Server Pro (pago) | Tem usuários, grupos e regras prontos. | Cobra por mês. A administração é por um site. Não cuida das pastas. | Descartado |
| 4. Cadastro próprio no servidor da empresa, pelo túnel | Não depende de nuvem. | Cada PC precisaria da senha do servidor para chegar ao cadastro, que é justamente a falha a corrigir. Também não funciona com o servidor desligado. | Descartado |

## O que foi decidido com o Breno

- Layout A, a paleta 4 e as cinco telas de `rede.html`:
  - Início do master;
  - Computadores;
  - Pessoas e permissões;
  - Convite;
  - Tela do usuário limitado.
- O Fortes sai.
- Os níveis Master, Técnico e Usuário, com permissões ajustáveis uma por uma.
- O fluxo de entrada:
  1. O master gera o link de convite.
  2. A pessoa clica e o OMNIA abre na rede.
  3. O pedido chega para o master.
  4. O master aprova, cria o usuário e a senha e passa para a pessoa.
  5. A pessoa digita uma vez, marca "lembrar neste computador", e depois o computador entra sozinho.
- Desinstalar só com o master.
- O cadastro central fica no Supabase (caminho 1).

## Como funciona

### Visão geral

```
 OMNIA (Windows/Android)                 Supabase (nuvem)
 ├─ interface (Flutter) ──── login, listas, aprovar ───► Auth + banco (RLS) + função omnia-admin
 ├─ serviço (Rust) ───────── sinal de presença 30 s ──► RPC omnia_presenca  ──► pg_cron marca quem saiu
 └─ serviço (Rust) ◄──────── RustDesk (controle remoto e túnel das pastas, como hoje)
                                                           ▲
 Link de convite: página no GitHub Pages ─► omnia://convite/<código>
```

- **A interface** fala com o Supabase por HTTP, com o pacote `http`, que já está no `pubspec`. Não entra o `supabase_flutter`, para não arriscar conflito de versões com o Flutter 3.24.5. *(decisão minha)*
- **O sinal de presença** sai do **serviço em Rust**, que fica ligado o tempo todo no Windows, até antes de alguém fazer login no computador. A janela do OMNIA pode estar fechada. O modelo é o laço de `src/hbbs_http/sync.rs`, e as chamadas usam `crate::post_request`. No Android, o sinal sai enquanto o app está aberto ou o serviço de compartilhamento está ligado. *(decisão minha)*
- **Sem o cadastro:** se o Supabase estiver fora do ar, o RustDesk e as pastas continuam funcionando como hoje. A lista, o histórico e o login ficam parados, e o app avisa "Sem contato com o cadastro da rede".

### Dados (Supabase, esquema `omnia`)

- `redes`: `id`, `nome`, `criada_em`.
- `membros`:
  - `id` (o mesmo de `auth.users.id`), `rede_id`;
  - `usuario` (único na rede, por exemplo `ana.recepcao`), `nome` (o nome mostrado);
  - `nivel` (`master`, `tecnico` ou `usuario`), `permissoes` (jsonb com as 6 chaves da lista de objetivos);
  - `ativo`, `criado_em`.
- `dispositivos`:
  - `id`, `rede_id`;
  - `rustdesk_id`, `nome_original`, `apelido`, `tipo` (`windows` ou `android`), `membro_id` (quem usa);
  - `token_hash`, que é o sha256 do token do aparelho;
  - `online`, `visto_em`, `conectado_desde`, `criado_em`.
- `eventos`:
  - `id`, `rede_id`, `dispositivo_id`, `membro_id`;
  - `tipo`: `conectou`, `desconectou`, `entrou_na_conta`, `saiu_da_conta`, `pedido`, `aprovado`, `recusado`, `renomeado` ou `permissoes_mudaram`;
  - `em`.
- `convites`: `id`, `rede_id`, `codigo` (por exemplo `GS-7K4P-29QX`), `criado_por`, `expira_em` (7 dias), `usos_max` (1), `usos`.
- `pedidos_entrada`:
  - `id`, `rede_id`, `convite_id`;
  - `rustdesk_id`, `nome_original`, `tipo`;
  - `segredo_hash`, que serve para o aparelho consultar o próprio pedido;
  - `token_hash`;
  - `situacao`, `decidido_por`, `decidido_em`, `membro_id`.
- `segredos_servidor`:
  - `rede_id`, `rustdesk_id_servidor`, `ip_lan`, `pastas` (hoje `Documentos=A:`);
  - `senha_tunel_h1`, que é o hash `sha256(senha_tunel + sal do servidor)` usado no login do RustDesk.
  - A senha do túnel não fica no banco. O cliente põe o `h1` como senha lembrada daquele servidor e consegue entrar no túnel. O `h1` funciona como uma credencial, por isso é protegido pela RLS e o master pode trocá-lo.
  - O `h1` só é lido pela RPC `omnia_dados_pastas()`, e só por quem tem a permissão "pastas". Essa senha libera só o túnel das pastas, e não a tela do servidor (veja "Travas").

**Regras de acesso (RLS):**
- Cada membro só vê as linhas da própria rede.
- `dispositivos` e `eventos` de outros aparelhos só aparecem para quem tem "ver computadores". Os demais veem só o próprio aparelho.
- `membros`, `convites`, `apelido` e permissões só o master altera.
- Escrever direto em `dispositivos.online` e `visto_em` é bloqueado. Esses campos só mudam pela RPC de presença.

**Contas:**
- O login do Supabase pede e-mail. Por isso cada usuário vira um e-mail sintético `<usuario>@<id-da-rede>.omnia.invalid`. O app pede só "usuário" e "senha".
- Confirmação de e-mail desligada.
- Antes de fixar o domínio, conferir se o Auth aceita `.invalid`; se não aceitar, usar um domínio do Breno. *(decisão minha)*

**Função `omnia-admin`** (Edge Function com a chave de serviço):
- Ações:
  - `criar_rede`: a primeira, que cria a rede e o master;
  - `aprovar_pedido`: cria o usuário com a senha que o master digitou, o nível e as permissões, e liga o aparelho do pedido a esse membro;
  - `recusar_pedido`;
  - `trocar_senha`;
  - `desativar_membro`;
  - `remover_aparelho`.
- Toda ação confere se quem chama é master daquela rede.
- `criar_rede` só funciona se o e-mail sintético ainda não existir. *(decisão minha)*
- `criar_rede` também cadastra o aparelho de onde ela foi chamada, ligado ao master, com o `token_hash` dele. O primeiro aparelho do master não passa por convite.
- `aprovar_pedido` aceita "sem pessoa". É o caso do servidor e de PCs de uso geral: o aparelho entra na rede sem conta, e a tela dele fica no modo de usuário limitado.

**RPCs com `security definer`:**
- `omnia_pedir_entrada(codigo, rustdesk_id, nome_original, tipo, segredo_hash, token_hash)`: chamável sem login. Valida o convite e cria o pedido.
- `omnia_situacao_pedido(segredo)`: sem login. Devolve `pendente`, `aprovado` (com `rede` e `usuario`) ou `recusado`.
- `omnia_presenca(token, rustdesk_id, versao)`:
  - chamável sem login, porque o token do aparelho é a credencial;
  - atualiza `visto_em`;
  - se o aparelho estava fora, marca online, grava `conectado_desde` e cria o evento `conectou`;
  - devolve um resumo das travas do aparelho para o serviço em Rust guardar.
- `omnia_dados_pastas()`: com login. Devolve o ID e o IP do servidor, as pastas e o `h1` da senha do túnel, se a pessoa tem a permissão.
- `omnia_definir_tunel(token, h1)`: chamável sem login, porque o token do aparelho é a credencial. Só funciona para o aparelho que o master marcou como servidor. É assim que o servidor publica o `h1`.

**O servidor da empresa:** ele entra na rede como qualquer aparelho, por convite e "sem pessoa". Na lista de Computadores, o master escolhe "Marcar como servidor da empresa", e com isso o `rustdesk_id_servidor` é gravado. No próximo sinal de presença, o serviço em Rust do servidor recebe `e_servidor: true`. Ele então:
1. gera uma senha de túnel aleatória, se ainda não tiver uma;
2. guarda o hash dela na própria configuração;
3. publica o `h1` com `omnia_definir_tunel`.

O IP do servidor na rede da empresa vem do próprio servidor, no sinal de presença, e não precisa ser digitado.

**`pg_cron` a cada minuto:** aparelho `online` com `visto_em` há mais de 90 segundos passa a `online = false` e ganha o evento `desconectou` com o horário de `visto_em`. Uma vez por dia, apaga os eventos com mais de 90 dias.

O SQL fica versionado em `supabase/omnia/NN-*.sql` no repositório. O Breno cola cada arquivo no editor SQL do Supabase, como já faz na escala. A função vai pelo editor de funções do painel.

### Convite

- O master gera o convite, e o app monta dois textos:
  - o link `https://<github-pages>/omnia/convite/#GS-7K4P-29QX`, que é uma página estática que abre `omnia://convite/GS-7K4P-29QX`;
  - o código solto, para quem preferir digitar.
- O WhatsApp não deixa clicar em `omnia://`, por isso a página. Publicar essa página no GitHub Pages precisa do OK do Breno, porque ela fica pública.
- **Abrir pelo link:**
  - No Windows, o esquema `omnia://` já é registrado na instalação: `get_uri_prefix()` usa o nome do app.
  - No Android, trocar `android:scheme="rustdesk"` por `omnia` no `AndroidManifest.xml`.
  - O `handleUriLink` (`flutter/lib/common.dart`) ganha a rota `convite`.
- **No aparelho que entra:**
  1. Gera o `segredo` do pedido e o `token` do aparelho, e guarda os dois na configuração do serviço com `bind.mainSetOption`. A configuração do serviço é a que o serviço em Rust lê.
  2. Chama `omnia_pedir_entrada`.
  3. Mostra "Pedido enviado" e consulta `omnia_situacao_pedido` a cada 10 segundos.
  4. Quando o pedido é aprovado, libera os campos de usuário e senha.
- **No master:** o pedido aparece no Início e na tela Pessoas, com o número no menu. "Aprovar e criar usuário" abre um formulário com usuário, nome, senha (o master digita), nível e computador.

### Login e "lembrar neste computador"

- O login usa usuário e senha no endpoint de token do Supabase Auth.
- Com "lembrar" marcado, o app guarda só o **refresh token** na configuração local, e nunca a senha. Ao abrir, ele renova a sessão sozinho.
- O app grava `entrou_na_conta` e `saiu_da_conta`.
- Se o refresh token for revogado, porque o master desativou a pessoa, o app volta para a tela de entrar.

### Presença e histórico

- **O serviço em Rust:**
  - a cada 30 segundos, chama `omnia_presenca` com o token do aparelho;
  - guarda as travas que voltam em `omnia-travas`, na configuração do serviço;
  - continua mandando o sinal sem o aparelho estar aprovado: a RPC só ignora.
- **No Android**, o serviço em Rust só roda com o compartilhamento de tela ligado. Por isso, enquanto o app está aberto, quem manda o sinal é a interface, pela mesma RPC e com o mesmo token.
- **Mais de uma pessoa no mesmo aparelho:** `dispositivos.membro_id` é quem está logado agora. Para trocar de pessoa, é preciso "sair da conta", que depende de permissão ou do desbloqueio do master. Os eventos guardam quem estava logado em cada momento.
- **"Conectado"** quer dizer que o OMNIA está ligado naquele aparelho, com internet. No Windows, isso é praticamente "o computador está ligado". *(decisão minha)*
- **A interface:**
  - lê `dispositivos` e `eventos` a cada 20 segundos enquanto a tela está aberta, sem Realtime, para ficar mais simples *(decisão minha)*;
  - "Conectado desde 07:58" vem de `conectado_desde`;
  - "Saiu às 12:14" vem do último `desconectou`.

### Travas (permissões)

1. **Na tela:** o menu, os botões e as configurações aparecem conforme as `permissoes` do membro. O que estiver travado mostra um cadeado e a faixa "Algumas opções são controladas pelo administrador".
   - "Desconectar da rede" cobre três coisas: o botão "Desconectar pasta", o "Parar serviço" das configurações e o "Sair" da bandeja do Windows. Sem essa permissão, os três somem.
   - "Sair da própria conta" cobre o botão de sair da conta OMNIA.
2. **Desbloquear no local:** o master digita o usuário e a senha dele. O app faz um login à parte, confere que é master da mesma rede, libera por 10 minutos e descarta essa sessão. *(decisão minha)* O app não troca a conta da pessoa.
3. **Na configuração do RustDesk:**
   - Com travas ativas, o app esconde o caminho para "Segurança", "Senha permanente", "Desinstalar" e o botão "Sair".
   - O PIN de desbloqueio do RustDesk (`main_set_unlock_pin`) recebe um valor aleatório que só o app conhece, para ninguém abrir as configurações por fora.
4. **Desinstalar:**
   - O `--uninstall` (`src/core_main.rs`) recusa quando `omnia-travas` diz "travado". Uma janela explica: "Para desinstalar, abra o OMNIA › Configurações › Desinstalar e entre com o usuário master". O botão do app, depois do desbloqueio, chama a desinstalação com a trava liberada.
   - Limitação conhecida: um administrador do Windows ainda consegue apagar o serviço na mão. A trava só é completa com a pessoa sem direito de administrador no Windows.
5. **Senha só do túnel, no servidor:**
   - O OMNIA do servidor guarda uma segunda senha, a `omnia-senha-tunel`, num hash como a permanente.
   - Em `src/server/connection.rs`, quando a senha recebida é a do túnel, a conexão só é aceita se o pedido de login for `PortForward` para `localhost` ou `127.0.0.1`, porta 445. Qualquer outro tipo é recusado.
   - Com isso, quem tem as pastas não vê a tela do servidor.
   - A senha permanente de verdade fica só com o master.
6. **Os outros computadores:** pessoas sem "acessar computadores" não recebem nenhuma senha de outro PC, e a lista nem aparece para elas. O master acessa com a senha permanente de sempre, que o RustDesk lembra. *(decisão minha: sem distribuir senhas de PCs pelo cadastro por agora)*
7. **O login do Windows nas pastas** (o usuário e a senha de `\\servidor\Documentos`): continua no Gerenciador de Credenciais de cada PC, como hoje. Ele é digitado uma vez por PC, na configuração, pelo master ou por quem já o usa. O OMNIA não manda esse login para o cadastro. *(decisão minha)*

### Interface

- **Paletas:** a paleta 4 é o tema claro. A paleta 3 (marinho e dourado escuro) vira o tema escuro, para quem escolher "Escuro" nas configurações. O padrão é o tema claro, mesmo com o Windows em modo escuro. *(decisão minha)*
- **Cores e fonte:**
  - Os tokens ficam em `MyTheme` (`flutter/lib/common.dart`) e são, na paleta 4:
    - fundo `#F5F7FA`, painéis `#FFFFFF` e linhas `#E1E6EE`;
    - marinho `#0B1F3A`, dourado `#C9A227` e texto de apoio `#5E6B7E`;
    - verde `#17803F`, cinza de desligado `#A4AFBD` e âmbar `#9A6A00`.
  - O verde das prévias era `#1C8A4C`. Ele foi escurecido para `#17803F` porque, sobre branco, ficava com contraste de 4,39, abaixo do mínimo de 4,5 para texto.
  - A fonte é a IBM Plex Sans (licença OFL), embutida como asset, para não depender de baixar pela internet. Os números usam algarismos tabulares.
- **Windows:**
  - `DesktopHomePage` vira o menu lateral com estes itens:
    - Início;
    - Computadores;
    - Pessoas;
    - Arquivos;
    - Configurações, que abre a aba de configurações existente.
  - No pé do menu ficam a pessoa logada e o ID deste computador.
  - O Início tem o cartão do servidor com o anel de três pontos (servidor ligado, rede da empresa, pasta conectada), as listas "Conectados agora" e "Hoje", e o "Acessar outro computador" quando a pessoa tem permissão.
  - Na fase 1, ainda sem a rede, o menu tem Início, Computadores, Arquivos e Configurações. A tela Computadores mostra as listas atuais do RustDesk (Recentes, Favoritos, Descobertos) com o estilo novo. Pessoas aparece na fase 2.
  - A tela **Arquivos** tem o cartão da pasta Documentos, que abre o A: no Explorador quando ela está conectada, e o botão "Transferir arquivos com o servidor", que é a transferência de arquivos do RustDesk. No Android, só a transferência.
- **Android:** as mesmas seções, numa barra embaixo. A tela Computadores vira uma lista com renomear por toque longo. O tablet usa o layout do Windows quando a largura passar de 900 px. *(decisão minha)*
- **O que sai:**
  - a faixa "Desenvolvido por RustDesk";
  - o cartão rosa de instalar, que vira uma faixa discreta no estilo novo;
  - o rodapé "configure seu próprio servidor";
  - o Fortes, inclusive em `kOmniaDefaultShares`, em `2-Instalar-OMNIA.ps1` e no `OMNIA-GUIA.md`.

## Fases e entregas

Cada fase termina com uma compilação, os instaladores publicados no release `omnia` e o teste do Breno.

1. **Interface nova, sem a rede.**
   - Tema, fonte, layout A no Windows e no Android, saída do Fortes e esquema `omnia://` no Android.
   - Mantém as funções de hoje.
   - É a entrega mais rápida e já muda a cara do app.
2. **Rede.**
   - Projeto no Supabase (SQL e função), criar a rede.
   - Convite com a página no GitHub Pages, pedido e aprovação, login com "lembrar".
   - Lista de computadores com renomear, conectados agora e histórico.
   - Presença pelo serviço em Rust.
   - Já nesta fase, a RLS separa as redes, e só o master altera pessoas, convites e apelidos.
   - A página do convite fica num branch `gh-pages` só com ela, para não publicar o resto da pasta `docs/`.
3. **Permissões e travas.**
   - Níveis, a RLS por permissão (quem vê os outros computadores) e travas na tela, desbloquear com o master.
   - Trava do desinstalar e senha só do túnel no servidor.
   - Pastas configuradas sozinhas pelo `omnia_dados_pastas`.

## O que precisa do Breno

- Criar o projeto no Supabase: um projeto novo, separado da escala. Depois, passar a URL e a chave `anon`. A chave `anon` é pública e pode ir no app.
- Colar o SQL e publicar a função no painel. O agente prepara os arquivos.
- Dar o OK para publicar a página do convite no GitHub Pages.
- No primeiro uso, criar a rede e a senha de master, digitando no próprio app.
- Testar cada fase nos computadores e no celular.

## Decisões minhas, para o Breno conferir

- O nível Técnico: acessa computadores e vê a lista, mas não mexe em pessoas nem desinstala.
- O tema escuro usa a paleta 3, e o padrão é o tema claro.
- A presença sai do serviço em Rust, a cada 30 segundos. Um computador é marcado como desconectado 90 segundos depois do último sinal.
- A tela atualiza a cada 20 segundos, sem tempo real.
- "Lembrar" guarda só o token de sessão, e nunca a senha.
- O desbloqueio do master vale por 10 minutos.
- O histórico guarda 90 dias.
- O convite vale 7 dias, para um aparelho.
- O master não distribui senhas dos PCs pelo cadastro por agora.
- O tablet usa o layout do Windows acima de 900 px de largura.
- O login do Windows nas pastas continua em cada PC e não vai para o cadastro.
- O servidor entra na rede "sem pessoa" e ganha sozinho uma senha que só abre o túnel das pastas. No banco fica só o hash dessa senha.
- "Desconectar da rede" trava também o "Parar serviço" e o "Sair" da bandeja.
- A ordem das fases: primeiro a interface, depois a rede, por último as travas.

## Deixado para quem constrói

- Os nomes exatos dos arquivos Dart e Rust novos. A sugestão é `flutter/lib/omnia/` (`api.dart`, `sessao.dart`, `permissoes.dart` e as páginas) e `src/omnia.rs`.
- Como montar o menu lateral dentro do `DesktopTabPage` sem quebrar as abas de conexão.
- O formato exato do código de convite e da resposta das RPCs.
- O texto final de cada mensagem de erro, seguindo o tom das prévias: direto, sem pedir desculpas, dizendo o que fazer.
- Os testes: as RPCs e a RLS com SQL de conferência no fim de cada arquivo (o editor do Supabase mostra só o último resultado); o Dart com `dart analyze` e testes de unidade onde houver lógica (permissões e estados de presença); e o Rust com `cargo check` e um teste da regra da senha do túnel.
