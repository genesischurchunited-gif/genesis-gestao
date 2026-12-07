// DIR-ISOLAMENTO-DADOS-FICTICIOS-PRODUCAO-20261207 · teste do verificador estático de promoção (sem banco, sem rede).
// Execução: node tests/isolamento-promocao.mjs
import assert from 'node:assert/strict';
import {readFileSync, readdirSync} from 'node:fs';
import {verificar, nivelSuperior, SOMENTE_HOMOLOGACAO} from '../supabase/promocao/verificar-isolamento.mjs';

const mig = readdirSync('supabase/migrations').filter(f => f.endsWith('.sql')).sort();
const bloqueadas = mig.filter(f => verificar('supabase/migrations/' + f).achados.length).map(f => f.slice(0, 14));
assert.deepEqual(bloqueadas, [...SOMENTE_HOMOLOGACAO.keys()], 'só as três migrações de homologação ficam fora do pacote');
console.log(`Migrações: ${mig.length - bloqueadas.length} liberadas, ${bloqueadas.length} somente homologação: OK`);

// O conteúdo é detectado mesmo fora de supabase/homologacao/ e com nome neutro (cópia renomeada para um pacote).
const conteudo = n => readFileSync('supabase/homologacao/' + n, 'utf8');
const ids = (n, t) => verificar('/pacote/forward.sql', t ?? conteudo(n)).achados.map(x => x.id);
assert.ok(ids('cenario-worship-ficticio-bahia.sql').includes('R2'), 'carga fictícia');
assert.ok(ids('cenario-worship-ficticio-bahia-requisitos.sql').includes('R2'), 'requisitos fictícios');
assert.deepEqual(ids('contas-teste-worship-bahia.sql').filter(x => x !== 'R5').sort(), ['R2', 'R3', 'R4'], 'contas de teste');
assert.ok(ids('excluir-registros-ficticios.sql').includes('R6'), 'saneamento destrutivo');
assert.ok(ids('revogar-contas-teste.sql').includes('R6'), 'revogação destrutiva');
assert.ok(ids(null, readFileSync('supabase/migrations/20261207110523_piloto_worship_cenario_ficticio.sql', 'utf8')).includes('R5'), 'carga executável detectada pelo conteúdo');
assert.ok(verificar('/x/supabase/homologacao/qualquer.sql', 'select 1;').achados.some(x => x.id === 'R0'), 'roteiro de homologação pelo caminho');
console.log('Roteiros do Homologa e cópias renomeadas: bloqueados pelo conteúdo: OK');

// Chamada dentro do corpo de função não executa na aplicação; no nível superior executa.
const corpo = "create function f() returns void language sql as $$ select genesis_private.cenario_x_aplicar() $$;";
assert.equal(ids(null, corpo).includes('R5'), false, 'definição não executa');
assert.equal(ids(null, corpo + '\nselect genesis_private.cenario_x_aplicar();').includes('R5'), true, 'chamada executa');
assert.equal(nivelSuperior("-- select cenario_a()\nselect 1;").includes('cenario'), false, 'comentário ignorado');
assert.deepEqual(ids(null, "-- e-mail de exemplo: x@example.com\ncreate table t(a int);"), [], 'comentário não bloqueia');
console.log('Corpo de função, comentário e chamada no nível superior: OK');

// Pacotes já promovidos em releases/ não transferem registro fictício.
for (const v of readdirSync('supabase/releases')) for (const f of readdirSync('supabase/releases/' + v))
  assert.deepEqual(verificar(`supabase/releases/${v}/${f}`).achados, [], `releases/${v}/${f}`);
console.log('Pacotes de supabase/releases: nenhum registro fictício: OK');
