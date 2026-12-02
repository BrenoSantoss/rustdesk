# OMNIA — acesso master automático e pastas da rede automáticas

Data: 2026-12-01. Pedido do Breno (master e TI), em áudio transcrito, depois
do teste da rodada 2. Desenho curto: o que ele descreveu, mais as decisões
que ficaram por minha conta (marcadas "decisão minha").

## O que ele quer

1. **Pastas da rede sem configurar nada.** A empresa compartilha pastas pelo
   Windows no servidor (ex.: `\\SVC-SERVIDOR\Documentos`, pasta `C:\Documentos`
   com "Compartilhar a pasta"). O OMNIA identifica essas pastas sozinho e
   conecta todas, sem pedir pasta, letra ou porta. Um botão "Conectar pastas"
   faz o papel do "conectar unidade de rede" e, além disso, conecta sozinho ao
   abrir.
2. **Acesso master automático.** Os computadores convidados para a intranet
   ficam acessíveis pelo master, com o usuário master dele, sem digitar senha:
   ver a tela, mexer, fazer alterações de administrador.
3. O master continua escolhendo o usuário de quem é convidado (já existe).
4. O app dele não pode travar: hoje as configurações de segurança ficam
   bloqueadas e o serviço do OMNIA sumiu depois de "Parar serviço" + reinstalar.

## Abordagens consideradas para o acesso master

- **Uma senha que o master escolhe, aplicada em todos.** Simples de digitar
  de qualquer lugar, mas todo computador precisa receber a senha; um
  funcionário com conhecimento técnico tira a senha do próprio PC e entra em
  todos os outros. Descartada.
- **Senha forte automática por computador (escolhida).** Cada computador da
  rede gera a própria senha (24 caracteres), aplica em si e guarda no cofre
  do Supabase (Vault). Só o master logado lê, e o OMNIA dele preenche sozinho
  ao conectar. O "usuário master" é a credencial, como ele pediu. Vazou a
  senha de um PC, só aquele PC abre.

## Como fica

### Cadastro (SQL 06)
- `omnia.dispositivos`: `acesso_segredo uuid` (id no Vault), `acesso_em`,
  `servico_ativo boolean`, `servico_em`.
- `omnia_informar_acesso(p_token, p_rustdesk_id, p_senha, p_servico)`: o
  computador (pelo token) grava a senha no Vault (nula = mantém) e diz se o
  serviço do OMNIA está ativo. Só computador que está numa rede.
- `omnia_senha_de(p_rustdesk_id)`: só o master ativo da mesma rede; devolve
  a senha e registra o evento `acesso_master`.
- `omnia_painel()` passa a mandar `acesso_master` e `servico_ativo` por
  computador; `omnia_pastas_da_rede` passa a mandar `host` (nome do Windows do
  servidor, para `\\SVC-SERVIDOR\pasta`).
- Gatilho: ao apagar o computador da rede, apaga o segredo do Vault.

### Computador da rede (Windows)
- Ao entrar na rede (ou ao abrir, se ainda não fez): gera a senha, aplica como
  senha fixa com acesso total, aceite só por senha e alteração remota das
  configurações liberada; publica; marca localmente que fez para esta rede.
  Falhou a publicação: tenta de novo na volta seguinte, com a mesma senha.
- Informa se o serviço está ativo (acesso de administrador precisa do OMNIA
  instalado com o serviço rodando).
- **Decisão minha:** o aviso "conectado" continua aparecendo na tela do
  funcionário (não precisa aceitar nada). É o padrão transparente; dá para
  esconder depois se a empresa avisar os funcionários por escrito.
- A linha "Senha de acesso" do pé do menu vira "Acesso master ativo", sem
  "Trocar", enquanto o computador está na rede (trocar ali quebraria o acesso).

### Master
- `connect()` preenche sozinho a senha quando o master está logado e o ID é
  de um computador da rede com acesso master pronto.
- Pessoas e computadores: botão "Acessar" em cada computador, situação do
  acesso ("pronto", "aguardando abrir o OMNIA novo", "sem serviço") e "Ver a
  senha de acesso" no menu, para usar de outro aparelho.
- Configurações de segurança e de rede abertas sem desbloquear no computador
  em que o master está logado.

### Pastas
- O servidor publica só pastas de disco (tipo 0 no registro), sem as de
  impressora e sem as administrativas.
- Os outros computadores conectam todas: reaproveitam a letra se a pasta já
  está ligada; senão usam a letra salva; senão a primeira livre de Z: para
  trás. Caminho pelo nome do servidor (usa o login do Windows já guardado),
  depois pelo IP; fora da empresa, pelo túnel (ainda com o problema
  conhecido).
- Conecta sozinho ao abrir quando o servidor da rede é conhecido; botão
  "Conectar pastas" no cartão, com a lista "✓ Z: Documentos".
- Sem engrenagem nem "Configurar" quando a rede já diz qual é o servidor.
  A configuração manual fica só para quem não está numa rede.

### Serviço sempre ativo
- Bandeja sem "Parar serviço" (é o que derrubou o PC do Breno).
- Instalar/atualizar sempre recria o serviço (limpa `stop-service`) e fecha
  cópias antigas `rustdesk.exe` que ficaram abertas e seguram o canal
  interno do OMNIA.
- No Início, se o serviço estiver parado: cartão "O OMNIA está parado neste
  computador" com "Ativar".

## Fora do escopo
- Túnel das pastas fora da empresa (depende do registro do servidor).
- Servidor de conexão próprio (decisão e conta do Breno).
