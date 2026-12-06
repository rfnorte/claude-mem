# Plano de Economia

Estado: proposta · Módulos: `scripts/economy/`, `scripts/construction/` · Valores: GAME_BALANCE.md §2, §5, §6

## 1. Objetivos
- Economia **profunda por decisões** (localização de depósitos, alocação de aldeões, timing de investimento), não por micro-gestão escondida.
- Estado económico sempre visível e auditável (stock, fluxos, inativos).
- Base para IA e para análise de balanceamento (estatísticas por minuto).

## 2. Componentes de dados
| Elemento | Onde vive | Notas |
|---|---|---|
| Stock por jogador | `PlayerState.resources: ResourceAmounts` | Inteiros; operações atómicas |
| Fonte de recurso | Entidade com `ResourceNodeComponent` | `amount`, `max_gatherers`, lista de recolectores ativos |
| Recolector | `GathererComponent` | `carry_type`, `carry_amount`, `target_node_id`, `dropoff_id` |
| Depósito | `BuildingDef.dropoff_types` | TC aceita tudo |
| População | `PlayerState.pop_used / pop_cap` | Cap = Σ pop dos edifícios concluídos, limitado pelo máximo da partida |

## 3. Ciclo de recolha (FSM do aldeão)
```
ToResource ─► Harvesting ─(carga cheia ou fonte esgotada)─► ToDropoff ─► Deposit ─┐
     ▲                                                                            │
     └────────────────────────── regressa à mesma fonte / vizinha ◄───────────────┘
```
- Taxa efetiva por tick = `gather_rate(tipo) × modificadores × TICK`; acumulação fracionária guardada no componente (sem perdas por arredondamento).
- Fonte esgotada → procura a fonte do mesmo tipo mais próxima (raio 8 células); se não houver → Idle + evento `VillagerIdle`.
- Depósito escolhido: o mais próximo **por distância de caminho estimada** (euclidiana com penalização por região diferente); recalculado quando um novo depósito é concluído.
- `max_gatherers` por fonte (árvore 2, arbusto 3, jazida 1 por célula adjacente) evita aglomerações irrealistas.

## 4. Fazendas
- Construídas por aldeões; não bloqueiam movimento; 1 agricultor por fazenda.
- Esgotam após X comida (GAME_BALANCE.md); fila de *re-sementeira* no Moinho (pré-paga) reconstrói automaticamente.
- Tecnologias aumentam capacidade e taxa.

## 5. Custos e transações
- `Economy.can_afford(player, cost)` e `Economy.spend(player, cost)` — `spend` falha atomicamente se não houver recursos (nunca stock negativo).
- Produção/investigação: custo pago **ao enfileirar**; cancelar devolve 100%.
- Construção: custo pago ao colocar a fundação; cancelar antes de concluir devolve a parte não usada (proporcional ao progresso restante).
- Reparação: custa 50% do custo proporcional ao HP reparado.

## 6. Mercado (Era da Expansão)
| Parâmetro | Valor inicial (a balancear) |
|---|---|
| Preço base (ouro por 100 un.) | Comida 100 · Madeira 100 · Pedra 130 |
| Variação por transação | ±3% do preço atual |
| Limites | 20–300 ouro |
| Recuperação | 1% por 10 s em direção ao preço base |
| Taxa | 30% (tecnologia *Guildas* reduz para 15%) |
Preços **por jogador** (sem mercado partilhado na v1.0 — sem multiplayer, simplifica a IA).

## 7. População
- Treino bloqueado se `pop_used + pop_cost > pop_cap`; mensagem "População máxima" + evento para a IA construir casas.
- Edifícios destruídos reduzem o cap; unidades existentes nunca são removidas por excesso.

## 8. Estatísticas económicas (telemetria local)
`EconomyStats` acumula por jogador e por minuto: recolhido por tipo, gasto por categoria, tempo de aldeões inativos, nº de aldeões,
tempo bloqueado por população. Alimenta: ecrã final, IA (perceção da própria economia) e exportação CSV para balanceamento
(`scripts/tools/export_match_stats.gd`).

## 9. Construção (resumo do contrato com a economia)
- Validação de colocação: dentro do mapa, células livres e exploradas, sem inimigos, terreno permitido, regras especiais (ex.: Mina perto de jazida é recomendado, não obrigatório).
- Progresso: `build_rate` por construtor com rendimento decrescente: `t_efetivo = t_base × 3 / (n + 2)` (1 aldeão = 100%; 4 aldeões ≈ 50% do tempo).
- HP durante construção = HP_max × (0,1 + 0,9 × progresso).

## 10. Testes
| Teste | Critério |
|---|---|
| Ciclo de recolha determinístico (1 aldeão, árvore a 3 células) | Madeira depositada em 60 s = valor teórico ±2% |
| `spend` atómico, cancelamentos e reembolsos | Stock nunca negativo; reembolsos exatos |
| Esgotamento e procura de fonte vizinha | Aldeão retoma em ≤ 1 s ou fica Idle com evento |
| Bloqueio por população | Fila não avança; evento emitido |
| Mercado: 10 vendas consecutivas | Preço segue a fórmula; limites respeitados |
| Rendimento de construção com 1–8 construtores | Segue a fórmula |
| Teste económico de referência (headless): 10 aldeões, 5 min, distribuição fixa | Totais dentro de ±3% do previsto em GAME_BALANCE.md |
