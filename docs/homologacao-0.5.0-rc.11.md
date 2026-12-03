# Gênesis | Gestão · 0.5.0-rc.11

[Homologação](https://homologacao-0-5.genesis-gestao.pages.dev/) · [Adendo 08, aprovado antes do código](https://github.com/genesischurchunited-gif/genesis-gestao/blob/2a2d1d23cde0fb1477d13601087e05867a49dd66/docs/adendos/08-consolidacao-execucao.md)

| Requisito | Entrega e limite |
| --- | --- |
| A08-02 | Sessões novas iniciam no modo restrito no servidor. A mudança explícita vale para a sessão e exige atribuição vigente. Abrange atribuições administrativas, eixo e hierarquia de GCs registrados no esquema. Vínculos pastorais ou ministeriais ainda sem representação e telas pessoais não implementadas continuam fora desta entrega. 2FA das operações protegidas é preservado. |
| A08-07 | Painel, lembrete interno do líder e cobrança usam o mesmo prazo de 24 horas. Encontro realizado com frequência em aberto continua pendente. Justificativa de não realização encerra a pendência. |
| A08-12 e A08-13 | Resumo da frequência dos vinculados por idade na data do encontro. Adolescentes já integram a frequência principal. A idade desconhecida aparece separadamente. Visitantes ainda não entram no novo resumo. |
| A08-14 | Capacidade conta vinculados ativos com idade conhecida de 12 anos ou mais. Continua permitida a vinculação acima da referência de 16. |
| A08-17 | Dois alertas de revisão, para Usuários e Permissões e Gestão de GCs. |

## Evidências

Migração `supabase/migrations/20261203001658_adendo08_sessao_prazo_frequencia_rc11.sql`. As suítes `modo_gc_escalas.sql` e `gc_adendo06.sql` exercitam modos por sessão, perfil sem competência, isolamento, prazo de 24 horas, frequência pendente e concluída, capacidade e classificação etária. Foram executadas com dados fictícios e reversão. Chromium em 390, 768 e 1440 px com API simulada verificou menu móvel, modo restrito, GCs, Agenda, Mapa, autenticação e 2FA.

## Reversão e limites

Restaurar os arquivos públicos da rc.10 e usar `supabase/homologacao/reverter-adendo08-rc11.sql` para restabelecer os contratos anteriores, preservando os dados. O SQL de reversão foi ensaiado em transação descartada. Produção permanece na rc.5. As dependências de esquema dos GCs e do modo da candidata requerem ensaio de promoção. O restante do A08 segue na matriz de `main`. Nenhum custo adicional foi contratado.
