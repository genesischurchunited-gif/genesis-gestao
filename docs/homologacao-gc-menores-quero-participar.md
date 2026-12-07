# Homologação · Quero participar de GC: menores (DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206, item 3)

Ambiente: Homologa (`parpcubvauslnoxszdis`; interface 0.5.8-rc.39 inalterada). Migração `20261207132816_gc_quero_participar_menores` (md5 do comando aplicado `7dbc8d789af9097dc4181ba15afcbc11`). Sem dados reais. Produção intocada.

## Regra

| Antes | Agora |
| --- | --- |
| Menor de 18 anos recebia "o interesse depende de representação legal válida" e não enviava | Menor com conta própria vinculada à ficha envia o interesse normalmente |

Mantidos: sessão válida; Genesiano do campus do GC; um único vínculo principal; GC com liderança habilitada (o autor não pode ser o líder); data de nascimento registrada; nenhum vínculo automático; nenhuma candidatura ministerial; nenhum acompanhamento pelo autor; a liderança vê o interesse só no Modo Gestão. A autorização do responsável continua exigida para **serviço ministerial** (item 2 da mesma ordem), fora deste recorte.

**Ponto para a Arquitetura:** a exigência de data de nascimento registrada foi mantida. Ela nasceu para verificar a idade; retirá-la seria mudança não pedida.

## Onde testar

Conta fictícia de Genesiano menor de 18 anos, com ficha e data de nascimento → Modo Genesiano → **Meu GC** → escolher GC com liderança → **Quero participar**. O líder do GC, no Modo Gestão, vê o interesse no painel do GC.

## Evidências (DEC-012)

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/gc_quero_participar.sql` (menor aceito, sem duplicação, sem vínculo, sem candidatura; menor em GC sem líder recusado; sem data recusado; líder recebe adulto e menor; ciente/encerrar; revogação; sem acesso direto) | Integrado no Homologa, dados fictícios, desfeito ao fim | 🟢 |
| Fluxo na URL oficial com conta de menor | Não executado (sem conta fictícia de menor com login) | ⚪ — Work |

## Reversão

Reaplicar a definição de `public.gc_interesse_enviar` da migração `20261206122523`.

## Encaminhamentos

Codex: revisão da migração e do teste. Work: vistoria com conta fictícia de menor. Instrução operacional (DIR-CENTRAL-INSTRUCOES-HUMANAS, CI08): a ação humana "Quero participar" só ganhou elegibilidade; o texto entra na Central de Instruções quando ela existir.
