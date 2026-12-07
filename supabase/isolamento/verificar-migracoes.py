#!/usr/bin/env python3
"""Verificador estático de isolamento (DIR-ISOLAMENTO-DADOS-FICTICIOS-PRODUCAO-20261207).

Percorre supabase/migrations/ e classifica cada migração pelo que ela EXECUTA ao ser aplicada:
  - DML de nível superior (insert/update/delete fora de corpos $$...$$);
  - chamadas de nível superior a funções definidas no próprio arquivo, cujo corpo grava em tabelas de pessoas/contas/derivados;
  - literais de nomes/contas de teste (Teste, example.com, FICTÍCIO).
Falha (código 1) se uma migração FORA de lista-somente-homologacao.txt gravar em tabela sensível ou contiver literal de teste
em comando executado. Não conecta a banco algum.
"""
import re, sys, pathlib
raiz = pathlib.Path(__file__).resolve().parents[2]
SENS = r'(public\.pessoas|auth\.users|auth\.identities|genesis_private\.(usuarios|cadastro_pessoal|vinculos_pessoa_campus|aceites_lgpd|batismos|historico_situacao_eclesiastica|trilha_excecoes|ministerio_vinculos|ministerio_vinculo_funcoes|ministerio_liderancas|comunicacao_equipe|escala_designacoes|escala_permutas|ensaio_frequencia|disponibilidade_ministerial|termos_lgpd|registros_ficticios|dados_ficticios|contas_teste_credenciais|atribuicoes_acesso|campus_responsaveis|gc_participantes|cursos_inscricoes|batismo_inscricoes|eventos_auditoria))'
TESTE = r"(\bTeste\b|example\.com|FICT[IÍ]CIO|ficticio-)"
lista = {l.split()[0] for l in (raiz/'supabase/isolamento/lista-somente-homologacao.txt').read_text().splitlines() if l.strip() and not l.startswith('#')}
falhas = 0
for f in sorted((raiz/'supabase/migrations').glob('*.sql')):
    v = f.name.split('_')[0]
    s = re.sub(r'--[^\n]*', '', f.read_text())
    corpos = {}
    for m in re.finditer(r'create\s+(?:or\s+replace\s+)?function\s+([a-z_.]+)\s*\(.*?(\$[a-z_]*\$)(.*?)\2', s, re.S | re.I):
        corpos[m.group(1).lower()] = m.group(3)
    topo = re.sub(r'(\$[a-zA-Z_]*\$).*?\1', ' <CORPO> ', s, flags=re.S)
    achados = []
    for m in re.finditer(r'(?im)^\s*(insert\s+into|update|delete\s+from)\s+([a-z_."]+)[^;]*', topo):
        if re.search(SENS, m.group(2), re.I): achados.append('DML ' + m.group(2))
        if re.search(TESTE, m.group(0)): achados.append('literal de teste em DML')
    for m in re.finditer(r'(?im)^\s*(?:select|perform)\s+([a-z_.]+)\s*\(', topo):
        corpo = corpos.get(m.group(1).lower(), '')
        alvos = sorted({x.group(2) for x in re.finditer(r'(insert\s+into|delete\s+from|update)\s+' + SENS, corpo, re.I)})
        if alvos: achados.append(f'chamada {m.group(1)}() grava em ' + ', '.join(alvos))
        if re.search(TESTE, corpo): achados.append(f'chamada {m.group(1)}() com literal de teste')
    if re.search(r'(?i)create\s+table\s+genesis_private\.contas_teste', topo): achados.append('estrutura de contas de teste')
    situacao = 'SOMENTE-HOMOLOGACAO' if v in lista else ('BLOQUEAR' if achados else 'PROMOVIVEL')
    if situacao == 'BLOQUEAR': falhas += 1
    print(f'{situacao:20} {f.name}' + (' | ' + '; '.join(dict.fromkeys(achados)) if achados else ''))
print(f'\nResultado: {"FALHA" if falhas else "OK"} ({falhas} migração(ões) promovível(is) com gravação sensível)')
sys.exit(1 if falhas else 0)
