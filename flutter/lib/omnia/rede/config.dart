// OMNIA: endereço e chave pública do cadastro da rede (Supabase).
//
// Vazios = sem rede: o app funciona como antes e o cartão da rede some.
// A chave "anon" é pública por desenho (as tabelas não abrem pela API; só
// as funções). A chave de serviço nunca vem para cá.

const String kOmniaSupabaseUrl = 'https://ixetqprgpaubzlgpvgvh.supabase.co';
const String kOmniaSupabaseAnonKey =
    'sb_publishable_IQvyfKTy9HTeLcseIz-4MA_znoIF-vx';
