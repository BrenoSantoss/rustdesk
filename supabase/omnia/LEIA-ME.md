# OMNIA: cadastro da rede no Supabase

Roteiro para deixar o cadastro da rede intranet pronto. Faça uma vez só, na ordem.

## 1. Criar o projeto

1. Entre em https://supabase.com/dashboard e clique em **New project**.
2. Use um projeto **novo**, separado da escala. Nome sugerido: `omnia-rede`. Região: São Paulo (South America).
3. Guarde a senha do banco num lugar seu. O OMNIA não precisa dela.

## 2. Login: só quem o master criar

Em **Authentication**:

1. **Sign In / Providers → Email:** deixe **Email** ligado e **Confirm email** desligado. Os usuários do OMNIA não têm e-mail de verdade.
2. **Sign In / Providers → User Signups:** **desligue "Allow new users to sign up"**. Assim ninguém cria conta sozinho com a chave pública. Os usuários só nascem pelo OMNIA, criados pelo master.

## 3. Colar o SQL

No **SQL Editor**, clique em **New query** e cole cada arquivo inteiro, na ordem, clicando em **Run** a cada um:

1. `01-esquema.sql`
2. `02-aparelho.sql`
3. `03-master.sql`
4. `04-servico.sql`

Cada arquivo termina numa tabela `omnia_conferencia`. **Todas as linhas precisam estar com `ok = true`.** A conferência testa e desfaz tudo, então não fica dado de teste no banco.

## 4. Publicar a função

1. Em **Edge Functions**, clique em **Deploy a new function → Via Editor**.
2. Nome: `omnia-admin`.
3. Apague o exemplo, cole o conteúdo de `supabase/functions/omnia-admin/index.ts` e clique em **Deploy**.
4. Nos detalhes da função, **desligue Verify JWT** ("Enforce JWT verification").
   - Por quê: o pedido de criar a rede vem do app só com a chave pública, e a chave nova do Supabase (`sb_publishable_...`) não é um JWT.
   - Fica seguro assim: a própria função confere o login do master em toda ação de master, e criar a rede só funciona uma vez, com o computador já registrado.

A função usa a chave de serviço que o próprio Supabase entrega a ela. Não precisa configurar segredo nenhum.

## 5. Passar os dados para o OMNIA

Em **Project Settings → API** (ou **Data API**), copie e mande no chat:

- **Project URL**, algo como `https://abcd1234.supabase.co`;
- a chave pública. Ela aparece como **Publishable key** (`sb_publishable_...`) ou, nos projetos com as chaves antigas, como **anon public**. Qualquer uma das duas serve.

A chave pública vai dentro do app e não abre nada sozinha. **Não mande a `service_role` nem a `secret`.**

## Se der errado

- **Uma linha da conferência veio `false`:** mande uma foto da tabela no chat. Pode rodar o mesmo arquivo de novo depois da correção; ele não duplica nada.
- **Apareceu "erro inesperado: ..." na conferência:** mande o texto inteiro dessa linha.
- **Erro ao rodar o arquivo, sem chegar na conferência:** mande a mensagem de erro e o número da linha.
- **O projeto pausou:** no plano grátis, o Supabase pausa o projeto depois de 7 dias sem uso. Entre no painel e clique em **Restore**. Com os computadores usando o OMNIA, isso não deve acontecer.
