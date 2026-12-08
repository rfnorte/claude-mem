# Economia e Construção

Estado: **implementado na F4 (brief "Fase 4")**. Mercado, estatísticas por minuto, reparação e re-sementeira continuam em plano (§6, §12).
Módulos: `scripts/economy/`, `scripts/construction/`; estado em `scripts/world/` (`ResourceStock`, `PlayerState`, `Building`, `Work`);
ordens contextuais em `scripts/selection/`; interface em `ui/scripts/`. Valores: GAME_BALANCE.md §1, §2, §5.

## 1. Objetivos e âmbito
- Economia **profunda por decisões** (localização de depósitos, alocação de aldeões, timing de investimento), não por micro-gestão escondida.
- Estado económico sempre visível (barra de recursos, população) e auditável (conservação testada; eventos e estatísticas).
- **Invariantes** (testados): nenhum valor negativo (stock, cargas, fontes); nenhum recurso criado ou perdido —
  `stock + cargas + o que resta nas fontes` é constante enquanto não há gastos; reembolsos nunca excedem o pago.
- Fora de âmbito na F4: combate (a caça não usa combate — §4), IA, treino de unidades, mercado, tecnologias, nevoeiro.

## 2. Dados
| Elemento | Onde vive | Notas |
|---|---|---|
| Tipos de recurso | `ResourceStock.TYPES` = comida, madeira, pedra, ouro | Inteiros; ordem fixa para UI e gravação |
| Stock por jogador | `PlayerState.stock: ResourceStock` | `add` (tudo ou nada, respeita `limit`), `spend` atómico, `can_afford` |
| Regras da partida | `GameRules` (`data/balance/game_rules.tres`) | Recursos iniciais, população máxima, aldeões iniciais, raio de procura, limite de stock |
| Fonte natural | `ObstacleDef` (`resource_type`, `resource_amount`, `gather_rate`, `max_gatherers`, `gather_inside`) | Árvore, veio de ouro, pedreira, carcaça. O que resta vive em `World._resource_left` (só fontes já tocadas) |
| Edifício | `BuildingDef` (estende `ObstacleDef`): `cost`, `build_time`, `max_hp`, `population`, `dropoff_types`, `player_buildable`, `menu_order` | Um edifício **é** um objeto do mapa (ocupa células, bloqueia ou não) + estado `Building` (dono, progresso, concluído) |
| Fazenda | `building.farm`: edifício que é também fonte (`resource_type = food`, `gather_inside`, não bloqueia) | §4 |
| Animal caçável | `UnitDef.harvest_obstacle` (veado → `obstacle.carcass`) | §4 |
| Trabalho do aldeão | `Entity.work: Work` (`task`, `phase`, `target_id`, `target_unit`, `target_cell`, `resource_type`, `carry_type`, `carry_amount`, `progress`, `attempts`) | `UnitDef.carry_capacity`, `gather_multiplier`, `can_build` |

Conteúdo é dados: um edifício ou fonte novos são um `.tres`; nenhum código conhece ids concretos fora de testes, arte e `MatchSetup`.

## 3. Ciclo de recolha (`EconomySystem`)
```
TO_TARGET ─(chegou à célula de trabalho)─► WORKING ─(carga cheia, outro tipo ou fonte esgotada)─► TO_DROPOFF ─(depósito)─┐
    ▲                                                                                                                  │
    └───────────────────────────── regressa à mesma fonte (ou à vizinha mais próxima) ◄────────────────────────────────┘
```
- Ordem: `GatherCommand` (unidades + objeto **ou** animal). Só unidades próprias com `carry_capacity > 0` aceitam; outras → `no_workers`.
- Por tick, a carga cresce `gather_rate × gather_multiplier × 0,05 s`; a parte fracionária fica em `Work.progress` (sem perdas por arredondamento).
  Cada unidade inteira **sai da fonte no mesmo passo em que entra na carga** (`World.take_resource`) — conservação exata.
- Ciclo teórico: `ticks = (C / taxa + 2·d / v) / 0,05`; medido dentro de ±0,5% (teste de cenário, tolerância ±2%).
- Célula de trabalho: `Approach.work_cell` — célula livre adjacente ao retângulo da fonte (ou dentro, se `gather_inside`), a mais próxima do aldeão.
- **Admissão** (`max_gatherers`): quem já está WORKING mantém o lugar; quem chega a uma fonte cheia procura outra do mesmo tipo
  (`ResourceFinder.nearest_source`, raio `resource_search_radius` = 8, distância e depois id) ou termina.
- Fonte esgotada → mesma procura; sem fonte → entrega a carga (se houver) e fica inativo (`worker_idle`).
- **Depósito**: o edifício próprio concluído mais próximo que aceita o tipo (`dropoff_types`); escolhido quando o aldeão para,
  não em cada tick da caminhada (otimização medida, §13). Entrega tudo ou nada (`stock.add`); recusa (limite) → `deposits_refused`, o aldeão espera.
- `DepositCommand`: entrega a carga num depósito escolhido (`nothing_to_deposit` sem carga, `invalid_target` se não aceitar o tipo).
- Entidades processadas por ordem de id; desempates por id ⇒ determinístico (hash igual após gravar/carregar a meio de uma recolha).

## 4. Fazendas e caça
- **Fazenda** (campo de cultivo, 3×3): construída como qualquer edifício; não bloqueia movimento; 1 agricultor; 250 comida; trabalha-se
  **dentro** do campo. O construtor que a conclui passa automaticamente a agricultor. Esgotada → removida do mapa (`resource_depleted`).
  Só o dono a pode cultivar e só depois de concluída.
- **Caça** sem combate: ordem sobre um animal (`target_unit`); o aldeão aproxima-se, o animal sai do mundo e no seu lugar fica o
  `harvest_obstacle` (carcaça, 300 comida, até 5 recolectores, `animal_harvested`); daí em diante é uma fonte normal.
  Os animais não fogem nem atacam (comportamento de fauna fica para fases com combate/IA).
- Re-sementeira e tecnologias de fazenda: em plano (GAME_BALANCE §2.4).

## 5. Custos e transações
- `ResourceStock.spend(cost)` é atómico: verifica tudo antes de tirar; falha sem alterar nada. `add` falha sem alterar se excederia o limite.
- **Construção**: o custo é pago **ao colocar** a fundação (`PlaceBuildingCommand`). Se o mapa recusar a colocação depois do pagamento,
  o custo é devolvido no mesmo passo.
- **Cancelar** (`CancelBuildingCommand`, só fundações próprias por concluir): devolve `Building.refund()` = `floor(custo × (1 − progresso))`
  por recurso, limitado a `[0, custo]`; o edifício sai do mapa no mesmo passo ⇒ não há duplo reembolso. Edifícios concluídos → `already_complete`.
- Reembolso que não cabe no stock (limite) → `stock_full`, nada muda.
- Produção/investigação (custo ao enfileirar, cancelar devolve 100%) e reparação (50% proporcional): fases seguintes.

## 6. Mercado (plano — Era da Expansão)
| Parâmetro | Valor inicial (a balancear) |
|---|---|
| Preço base (ouro por 100 un.) | Comida 100 · Madeira 100 · Pedra 130 |
| Variação por transação | ±3% do preço atual |
| Limites | 20–300 ouro |
| Recuperação | 1% por 10 s em direção ao preço base |
| Taxa | 30% (tecnologia *Guildas* reduz para 15%) |
Preços **por jogador** (sem mercado partilhado na v1.0 — sem multiplayer, simplifica a IA).

## 7. População (`PopulationSystem`)
- `PlayerState.population_used` = Σ `population_cost` das unidades vivas; `population_cap` = min(Σ `population` dos edifícios **concluídos**,
  `GameRules.population_max` = 200). Recontado em cada tick e após alterações de setup.
- `population_room()` limita a criação: `MatchSimulation.spawn_units(..., respect_population = true)` cria no máximo o espaço livre.
  O treino de unidades (F5+) usará a mesma verificação; o spawn de debug respeita o limite salvo opção "Ignorar população".
- Animais têm `population_cost = 0`. Unidades existentes nunca são removidas por excesso.
- UI: a população fica a vermelho quando `used ≥ cap`.

## 8. Estado e gravação
- `World.to_dict` **v2** acrescenta `players` (stock por tipo), `buildings` (id, def, dono, origem, progresso, concluído) e `resources`
  (pares `[id, restante]` só das fontes tocadas). Cada entidade grava `work`.
- **Migração v1 → v2**: um mundo v1 carrega com a parte económica vazia (sem jogadores, edifícios ou recursos tocados; `work` vazio).
  Prova: `tests/fixtures/saves/world_v1.json`, gravado pela build da F1★b, e teste de carregamento.
- Dados inconsistentes (edifício sem objeto no mapa, def diferente, restante ≤ 0 ou > def, jogador repetido) ⇒ `from_dict` recusa (`null`).
- Gravar e recarregar a meio de uma recolha ou construção reproduz o mesmo hash de estado.

## 9. Construção (`scripts/construction/`)
- **Colocação** (`PlacementRules.check`, partilhada pelo comando e pela pré-visualização), por ordem: def construível
  (`unknown_building`), jogador (`unknown_player`), cada célula — dentro do mapa (`out_of_bounds`), terreno construível e permitido
  (`bad_terrain`), sem objeto do mapa (`blocked`), sem unidade de outro dono ou animal (`units_in_the_way`) — e por fim recursos
  (`not_enough_resources`). As unidades **próprias** na área são afastadas para a célula livre mais próxima.
- Exploração/visibilidade das células: quando houver nevoeiro (fase de visão).
- **Construtores**: `PlaceBuildingCommand` com aldeões selecionados atribui-os logo; `BuildCommand` junta construtores a uma fundação própria.
- **Progresso** (`ConstructionSystem`): por tick, `progresso += (n + 2) / (3 × build_time) × 0,05` com `n` construtores em trabalho
  ⇒ `t = build_time × 3 / (n + 2)` (1 aldeão = 100%; 4 ≈ 50%). Verificado para 1–4 construtores.
- **Etapas** (`Building.stage()`): alicerces `< 1/3` · estrutura `< 2/3` · paredes · concluído. Cada mudança emite
  `World.building_changed` (a vista troca o sprite); a conclusão emite `building_completed` e passa a contar para população e depósitos.
- HP durante a construção = `max_hp × (0,1 + 0,9 × progresso)` (sem dano até haver combate).
- Construtores sem alvo válido (fundação removida, de outro dono) ficam inativos.

## 10. Início de partida (`MatchSetup`)
- Paço da Vila concluído no local livre mais próximo do centro (retângulo + margem 2, terreno construível e livre); 3 aldeões à porta;
  recursos iniciais de `GameRules`.
- Garante a uma distância razoável (≤ 13 células): um veio de ouro, uma pedreira e ≥ 8 árvores (bosque de 10 se faltar); 3 veados a 6–13 células.
  Nunca coloca objetos colados ao Paço nem sobre unidades. Mapas sem espaço (água) ⇒ fallback sem Paço (aldeões soltos).
- Determinístico pela semente do mapa (testado em continental 128² com 5 sementes).

## 11. Interface e ordens
| Ação do jogador | Como |
|---|---|
| Selecionar aldeão / edifício | Clique (edifício quando não há unidade própria por baixo); o edifício fica contornado |
| Escolher tarefa | Painel de comandos: **Construir** (lista de edifícios com custo; indisponíveis a cinzento), **Recolher** (depois clicar numa fonte), **Parar** |
| Ordenar recolha | Clique direito **contextual** (`OrderResolver`): animal → caçar; fonte/fazenda própria → recolher; fundação própria → construir; depósito com carga → entregar; resto → mover |
| Colocar edifício | Fantasma translúcido segue o cursor, células verdes/vermelhas e sprite tingido pelo veredicto |
| Confirmar / cancelar | Clique esquerdo confirma (Shift mantém o modo para colocar outro); clique direito ou Esc cancela (Esc não abre a pausa enquanto há modo ativo) |
| Cancelar fundação | Selecionar a fundação → "Cancelar construção (devolve …)" |
- Recusas mostram a razão traduzida (`REJECT_<razão>`) na mensagem do HUD; conclusões mostram "Edifício concluído".
- Barra de recursos no topo (comida, madeira, pedra, ouro, população usada/limite); painel de seleção com tarefa, carga, etapa, HP, depósito,
  população fornecida e recurso restante; info de célula mostra o recurso restante.
- Aldeões a trabalhar ficam virados para o alvo e animam a 5 fps; os edifícios mudam de sprite por etapa; os campos ficam por baixo das unidades.

## 12. Eventos e estatísticas
- Eventos (fila do `World`, flush no fim do tick): `building_placed`, `building_completed`, `building_cancelled`, `resource_depleted`,
  `animal_harvested`, `worker_idle`, `command_rejected` (com razão), `resources_deposited` (F8: unidade, jogador, recurso, quantidade —
  alimenta o texto flutuante "+N" do HUD; não altera estado).
- `World.stats` (contadores): `gathered_<tipo>`, `deposited_<tipo>`, `buildings_placed/completed/cancelled`, `units_evicted`,
  `deposits_refused`, `no_dropoff_ticks`.
- Plano: `EconomyStats` por jogador e por minuto (recolhido, gasto, tempo inativo, bloqueio por população) para ecrã final, IA e CSV.

## 13. Testes e métricas
| Teste | Critério | Estado |
|---|---|---|
| Ciclo determinístico (1 aldeão, árvore a 3 células) | Ticks = fórmula ±2% | ✔ (±0,5%) |
| `spend`/`add` atómicos, limites, valores negativos recusados | Stock nunca negativo | ✔ |
| Esgotamento, fonte cheia, procura de vizinha, carga parcial | Retoma ou fica inativo com evento | ✔ |
| Caça, fazenda (1 agricultor), limite por árvore | Regras de §3–4 | ✔ |
| Conservação em 3000 ticks com recolha mista | Totais constantes, nada negativo | ✔ |
| Colocação: uma verificação por razão, ordens estrangeiras e alvos inválidos | Razão correta, mundo inalterado | ✔ |
| Construção com 1–4 construtores, etapas, cancelamento e reembolso | Fórmula; `floor`; sem duplo reembolso | ✔ |
| População: limite, máximo das regras, spawn limitado | §7 | ✔ |
| Gravação v2 round-trip, v1 real, dados inconsistentes | §8 | ✔ |
| Interface: barra, painel, colocação (Shift, recusa, Esc, clique direito), cancelar, recolher, clique direito contextual, vistas por etapa | `test_economy_session.gd` | ✔ |
| Benchmark (`tests/performance/bench_economy.gd`) | p95 ≤ orçamentos de TECHNICAL_ARCHITECTURE §12 | ✔ 100/250/500 (ver DEVELOPMENT_LOG F4) |
| Teste económico de referência de 5 min (GAME_BALANCE §2.3) | ±3% | Pendente: precisa de bagas (fora do âmbito F4) |
