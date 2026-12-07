#!/usr/bin/env node
// DIR-ISOLAMENTO-DADOS-FICTICIOS-PRODUCAO-20261207 · verificador estático do pacote de promoção.
// Regra do Diretor: migram as funcionalidades, não os dados fictícios usados nos testes.
// Uso: node supabase/isolamento/verificar-pacote.mjs [arquivo.sql ...]
//   Sem argumentos: classifica todas as migrações versionadas de supabase/migrations.
//   Com argumentos: verifica os arquivos do pacote (migrações ou forward.sql de supabase/releases/<versão>/).
// Complementa verificar-migracoes.py (que classifica supabase/migrations): este verifica qualquer arquivo de pacote, inclusive
// forward.sql e cópias renomeadas de roteiros do Homologa, e o saneamento destrutivo pelo marcador.
// Saída 0: nenhum arquivo do pacote transfere registro fictício. Saída 1: há bloqueio; a promoção afetada não segue.
// Não conecta a banco algum; lê só arquivos do repositório.
import {readFileSync, readdirSync} from 'node:fs';
import {basename, join, relative, sep} from 'node:path';
import {fileURLToPath} from 'node:url';

const raiz = join(fileURLToPath(new URL('.', import.meta.url)), '..', '..');

// Migrações exclusivas do Homologa: fonte única em supabase/isolamento/lista-somente-homologacao.txt (também usada por verificar-migracoes.py).
export const SOMENTE_HOMOLOGACAO = new Map(readFileSync(join(raiz, 'supabase', 'isolamento', 'lista-somente-homologacao.txt'), 'utf8')
  .split('\n').filter(l => l.trim() && !l.startsWith('#')).map(l => { const [v, ...m] = l.trim().split(/\s+/); return [v, m.join(' ')]; }));

// Retira comentários de linha e o conteúdo de blocos com cifrão ($$ ... $$), deixando só os comandos executados na aplicação.
export function nivelSuperior(sql) {
  const semComentario = sql.replace(/--[^\n]*/g, '');
  let saida = '', i = 0;
  for (;;) {
    const m = /\$([A-Za-z_]*)\$/.exec(semComentario.slice(i));
    if (!m) { saida += semComentario.slice(i); break; }
    const inicio = i + m.index;
    saida += semComentario.slice(i, inicio);
    const fim = semComentario.indexOf(m[0], inicio + m[0].length);
    if (fim < 0) break;
    saida += ' $corpo$ ';
    i = fim + m[0].length;
  }
  return saida;
}

const REGRAS = [
  {id: 'R2', motivo: 'grava no marcador de registros fictícios', teste: s => /insert\s+into\s+genesis_private\.registros_ficticios/i.test(s)},
  {id: 'R3', motivo: 'grava credenciais de contas de teste', teste: s => /insert\s+into\s+genesis_private\.contas_teste_credenciais/i.test(s)},
  {id: 'R4', motivo: 'contém endereço de e-mail de teste (example.com/example.invalid)', teste: s => /@example\.(com|invalid)/i.test(s.replace(/--[^\n]*/g, ''))},
  {id: 'R5', motivo: 'chama, na aplicação, função de cenário fictício', teste: s => /\bselect\s+[a-z_.]*(cenario|ficticio|ficticia)[a-z_]*\s*\(/i.test(nivelSuperior(s))},
  {id: 'R6', motivo: 'apaga ou altera dados com base no marcador fictício (saneamento destrutivo exige autorização específica)',
    teste: s => s.replace(/--[^\n]*/g, '').split(';').some(c => /\b(delete|update)\b/i.test(c) && /registros_ficticios/i.test(c))},
];

export function verificar(caminho, texto = readFileSync(caminho, 'utf8')) {
  const achados = [];
  const rel = relative(raiz, caminho) || caminho;
  if (rel.split(sep).includes('homologacao')) achados.push({id: 'R0', motivo: 'roteiro de supabase/homologacao/ (somente Homologa)'});
  const versao = basename(caminho).match(/^(\d{14})_/)?.[1];
  if (versao && SOMENTE_HOMOLOGACAO.has(versao)) achados.push({id: 'R1', motivo: 'migração somente de homologação: ' + SOMENTE_HOMOLOGACAO.get(versao)});
  for (const r of REGRAS) if (r.teste(texto)) achados.push({id: r.id, motivo: r.motivo});
  return {arquivo: rel, achados};
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const alvos = process.argv.slice(2);
  const arquivos = alvos.length ? alvos : readdirSync(join(raiz, 'supabase', 'migrations')).filter(f => f.endsWith('.sql')).sort()
    .map(f => join(raiz, 'supabase', 'migrations', f));
  let bloqueios = 0;
  for (const a of arquivos) {
    const {arquivo, achados} = verificar(a);
    if (achados.length) { bloqueios++; console.log('BLOQUEADO  ' + arquivo); for (const x of achados) console.log('           ' + x.id + ' · ' + x.motivo); }
    else if (alvos.length) console.log('liberado   ' + arquivo);
  }
  console.log(`\n${arquivos.length} arquivo(s) verificado(s); ${bloqueios} bloqueado(s).`);
  if (!alvos.length) console.log('Sem argumentos, a lista acima mostra as migrações que nunca entram em pacote de promoção.');
  process.exit(alvos.length && bloqueios ? 1 : 0);
}
