// OMNIA: função "omnia-admin" do Supabase (Edge Function).
//
// Cuida do que precisa da chave de serviço: criar a rede com o master e
// criar, trocar a senha ou desativar usuários no Supabase Auth. Tudo o resto
// (convites, painel, renomear) são funções SQL chamadas direto pelo app.
//
// A chave de serviço vem de SUPABASE_SERVICE_ROLE_KEY, que o próprio
// Supabase fornece à função. Nenhuma senha é registrada em log.
//
// Corpo: {"acao": "...", ...}. Resposta: 200 com o resultado, ou 4xx/5xx
// com {"erro": "<codigo>"}.

import { createClient } from "jsr:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const USUARIO = /^[a-z0-9._-]{3,32}$/;
const NIVEIS = ["master", "tecnico", "usuario"];

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

class Erro extends Error {
  constructor(public codigo: string, public status = 400) {
    super(codigo);
  }
}

const admin = createClient(SUPABASE_URL, SERVICE_KEY, {
  auth: { persistSession: false, autoRefreshToken: false },
});

function resposta(corpo: unknown, status = 200): Response {
  return new Response(JSON.stringify(corpo), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

async function rpc<T>(nome: string, args: Record<string, unknown>): Promise<T> {
  const { data, error } = await admin.rpc(nome, args);
  if (error) {
    const codigo = error.message || "erro_banco";
    throw new Erro(codigo, codigo === "nao_autorizado" ? 403 : 400);
  }
  return data as T;
}

function emailSintetico(usuario: string, redeId: string): string {
  return `${usuario}@${redeId}.omnia.invalid`;
}

function conferirSenha(senha: unknown): string {
  if (typeof senha !== "string" || senha.length < 8) throw new Erro("senha_fraca");
  return senha;
}

function conferirUsuario(u: unknown): string {
  const s = typeof u === "string" ? u.trim().toLowerCase() : "";
  if (!USUARIO.test(s)) throw new Erro("usuario_invalido");
  return s;
}

function conferirTexto(t: unknown, codigo: string, max: number): string {
  const s = typeof t === "string" ? t.trim() : "";
  if (s.length === 0 || s.length > max) throw new Erro(codigo);
  return s;
}

function conferirNivel(n: unknown): string {
  if (typeof n !== "string" || !NIVEIS.includes(n)) throw new Erro("nivel_invalido");
  return n;
}

/** O master que fez a chamada, pelo access token do Supabase Auth. */
async function masterDaChamada(req: Request): Promise<{ id: string; redeId: string }> {
  const jwt = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!jwt) throw new Erro("nao_autorizado", 401);
  const { data, error } = await admin.auth.getUser(jwt);
  if (error || !data?.user) throw new Erro("sessao_expirada", 401);
  const r = await rpc<{ rede_id: string }>("omnia_srv_master_de", { p_user_id: data.user.id });
  return { id: data.user.id, redeId: r.rede_id };
}

async function criarUsuarioAuth(usuario: string, redeId: string, senha: string): Promise<string> {
  const { data, error } = await admin.auth.admin.createUser({
    email: emailSintetico(usuario, redeId),
    password: senha,
    email_confirm: true,
  });
  if (error || !data?.user) {
    const msg = (error?.message ?? "").toLowerCase();
    if (msg.includes("already") || msg.includes("exists")) throw new Erro("usuario_existe");
    if (msg.includes("password")) throw new Erro("senha_fraca");
    if (msg.includes("email")) throw new Erro("email_recusado");
    throw new Erro("erro_auth");
  }
  return data.user.id;
}

async function apagarUsuarioAuth(id: string): Promise<void> {
  try {
    await admin.auth.admin.deleteUser(id);
  } catch (_) {
    // Sem como fazer mais nada aqui; o usuário órfão não entra em rede nenhuma.
  }
}

async function criarRede(b: Record<string, unknown>) {
  const token = typeof b.token === "string" ? b.token : "";
  const rustdeskId = conferirTexto(b.rustdesk_id, "id_invalido", 32);
  const nomeRede = conferirTexto(b.nome_rede, "nome_rede_invalido", 40);
  const usuario = conferirUsuario(b.usuario);
  const nome = conferirTexto(b.nome, "nome_invalido", 60);
  const senha = conferirSenha(b.senha);
  const redeId = crypto.randomUUID();
  const userId = await criarUsuarioAuth(usuario, redeId, senha);
  try {
    return await rpc<{ rede_id: string }>("omnia_srv_criar_rede", {
      p_rede_id: redeId,
      p_user_id: userId,
      p_token: token,
      p_rustdesk_id: rustdeskId,
      p_nome_rede: nomeRede,
      p_usuario: usuario,
      p_nome: nome,
    });
  } catch (e) {
    await apagarUsuarioAuth(userId);
    throw e;
  }
}

async function criarUsuario(req: Request, b: Record<string, unknown>) {
  const m = await masterDaChamada(req);
  const usuario = conferirUsuario(b.usuario);
  const nome = conferirTexto(b.nome, "nome_invalido", 60);
  const nivel = conferirNivel(b.nivel);
  const senha = conferirSenha(b.senha);
  const userId = await criarUsuarioAuth(usuario, m.redeId, senha);
  try {
    return await rpc<{ id: string }>("omnia_srv_criar_membro", {
      p_master: m.id,
      p_user_id: userId,
      p_usuario: usuario,
      p_nome: nome,
      p_nivel: nivel,
    });
  } catch (e) {
    await apagarUsuarioAuth(userId);
    throw e;
  }
}

async function trocarSenha(req: Request, b: Record<string, unknown>) {
  const m = await masterDaChamada(req);
  const membroId = conferirTexto(b.membro_id, "membro_invalido", 64);
  const senha = conferirSenha(b.senha);
  await rpc("omnia_srv_membro", { p_master: m.id, p_membro_id: membroId });
  const { error } = await admin.auth.admin.updateUserById(membroId, { password: senha });
  if (error) {
    throw new Erro((error.message ?? "").toLowerCase().includes("password") ? "senha_fraca" : "erro_auth");
  }
  return {};
}

async function desativarMembro(req: Request, b: Record<string, unknown>) {
  const m = await masterDaChamada(req);
  const membroId = conferirTexto(b.membro_id, "membro_invalido", 64);
  await rpc("omnia_srv_desativar_membro", { p_master: m.id, p_membro_id: membroId });
  const { error } = await admin.auth.admin.updateUserById(membroId, { ban_duration: "876000h" });
  if (error) throw new Erro("erro_auth");
  return {};
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return resposta({ erro: "metodo_invalido" }, 405);
  try {
    const corpo = (await req.json().catch(() => ({}))) as Record<string, unknown>;
    switch (corpo.acao) {
      case "criar_rede":
        return resposta(await criarRede(corpo));
      case "criar_usuario":
        return resposta(await criarUsuario(req, corpo));
      case "trocar_senha":
        return resposta(await trocarSenha(req, corpo));
      case "desativar_membro":
        return resposta(await desativarMembro(req, corpo));
      default:
        throw new Erro("acao_invalida");
    }
  } catch (e) {
    if (e instanceof Erro) return resposta({ erro: e.codigo }, e.status);
    // Só o tipo do erro: a mensagem pode trazer dados da chamada.
    console.error("omnia-admin: erro interno", e instanceof Error ? e.name : typeof e);
    return resposta({ erro: "erro_interno" }, 500);
  }
});
