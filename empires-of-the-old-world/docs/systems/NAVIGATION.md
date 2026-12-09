# Navegação, Pathfinding e Formações

Estado: **implementado (F1★b — brief "Fase 3 — Unit System & Pathfinding")** para movimento de unidades 1×1 e a formação
"Compacta"; formações com forma (Linha, Caixa, …), *steering* contínuo e portões continuam proposta (§9).
Módulos: `scripts/navigation/`, `scripts/formations/`, `scripts/units/` · ADR-003, ADR-019–ADR-023

## 1. Objetivos e requisitos
| Requisito | Alvo | Estado (F1★b) |
|---|---|---|
| Correção | Unidades chegam ao destino ou ao ponto alcançável mais próximo; nunca ficam presas > 3 s sem reagir | Cumprido nos 15 cenários: reação (desvio) após 0,4 s bloqueada; desistência explícita (`unit_stuck`) após 5 s |
| Escala | 100 unidades a pedir caminhos simultaneamente sem quebra de frame (MVP); 500 na v1.0 | Medido (§10): 100 → tick p95 0,6–2,2 ms; 500 → p95 4,1–10,3 ms |
| Mapas | 96² a 160² células (testado até 256²) | Benchmark em 160² |
| Dinâmica | Construção/destruição atualizam a navegação no mesmo tick | `NavGrid` e `RegionMap` seguem os sinais do `WorldMap` (mesmo tick); as unidades corrigem o caminho quando o passo seguinte fica bloqueado |
| Grupos | Movimento de grupo coeso, sem "fila indiana" e sem amontoados no destino | Destinos distintos por unidade (§6); sem caminho partilhado nem velocidade de grupo (§9) |

## 2. Modelo de grelha e ocupação (ADR-019 — substitui a proposta "unidades não bloqueiam células")
- Uma célula lógica = um tile iso 64×32. Transitável = terreno transitável ∧ sem obstáculo (ADR-015); custo = `TerrainDef.move_cost`
  (floresta 1,25, restantes 1,0).
- **Uma unidade por célula.** `UnitOccupancy` (World) guarda dois `PackedInt32Array` do tamanho do mapa:
  - `occupant` — quem está (ou está a entrar) na célula;
  - `destination` — que unidade reservou a célula como destino final.
- Um passo **reserva a célula seguinte antes de entrar** e **liberta a anterior a meio do passo**. Só o titular pode libertar.
  Duas unidades nunca estão nem entram na mesma célula (invariante verificado em todos os cenários por `NavFixture.check_invariants`).
- Posições contínuas em `float` (unidades de célula); velocidade = `UnitDef.speed / move_cost` da célula de destino; o tempo que sobra
  de um passo encadeia no seguinte dentro do mesmo tick (sem perda de velocidade por arredondamento).
- Porquê ocupação exclusiva e não *steering* com células partilhadas (proposta original): determinismo simples, invariantes testáveis,
  sem sobreposição visual nem oscilação, e base direta para recolha/construção (célula adjacente livre). Custo: congestionamento tem de ser
  resolvido por regras explícitas (§5) e o movimento é célula-a-célula.

## 3. Pathfinding global — `NavGrid` (`AStarGrid2D`)
- `diagonal_mode = ONLY_IF_NO_OBSTACLES` (sem cortar cantos), heurística octile, pesos = `move_cost`. **Sem JPS**: o JPS do Godot ignora
  pesos; com floresta a 1,25 daria caminhos errados. Medido sem JPS: A* médio 0,08–0,34 ms em 160² (§10).
- Sincronizado com `WorldMap.terrain_changed`/`obstacle_*` (uma célula de cada vez, sem *re-bake*).
- `find_path(from, to, avoid)`: `avoid` é uma célula tornada sólida **só durante essa consulta** (desvio de um bloqueio, §5).
  A célula de partida é aceite mesmo que entretanto tenha ficado sólida (unidade apanhada por um obstáculo novo).
- Caminho = lista de células (sem a de partida). **Sem *string pulling*** (decisão adiada, §9): os ziguezagues são limitados pelo octile.

## 4. Regiões conectadas — `RegionMap` (World)
- *Flood fill* 4-conexo das células transitáveis; aquecido no construtor do `MatchSimulation` para não pesar no primeiro clique.
  160² continental: 139 regiões.
- **Atualização incremental (F11, ADR-071).** Antes, qualquer mudança do mapa (árvore abatida, fundação colocada) obrigava a recalcular
  tudo na consulta seguinte: ~46 ms num 128², o pico de tick das partidas IA vs IA. Agora:
  - **obstáculo removido:** as células libertadas juntam-se à única região à volta;
  - **obstáculo colocado:** as células saem da região se uma pesquisa local (retângulo do obstáculo + 2 células) provar que as células
    vizinhas continuam ligadas;
  - **recálculo total** (preguiçoso, na consulta seguinte) só numa divisão ou fusão real, num bolsão isolado ou numa mudança de terreno.
- O recálculo total usa uma cache de transitabilidade (`PackedByteArray`, atualizada pelos mesmos sinais) e uma fila fixa:
  128² 32,7 → 1,8 ms; 256² 131 → 6,5 ms. Medido por `tests/performance/bench_regions.gd`.
- A numeração das regiões pode diferir de um recálculo total, mas a partição é a mesma (teste de propriedade com 600 edições aleatórias);
  o código só compara regiões por igualdade. Contadores `rebuilds` e `local_updates` para testes.
- 4-conexo é conservador em relação ao A* (que só usa diagonais com os dois ortogonais livres): duas células na mesma região têm sempre caminho.
- Destino noutra região → substituído pela célula livre mais próxima **na região da unidade** (§6). Nunca se pede um A* impossível.

## 5. Pedidos, movimento e congestionamento
**Fila com orçamento (ADR-021).** `PathRequestQueue` (FIFO sem duplicados) processada pelo `PathfindingSystem` com **16 pedidos por tick**
(`Navigator.DEFAULT_BUDGET`). Orçamento por **contagem** e não por tempo: o resultado não depende da velocidade da máquina (determinismo,
gravação). Medido: 8/16/32 pedidos (§10). Enquanto espera, a unidade fica em `PATH_PENDING` e não se move (latência máx. observada:
500 ordens simultâneas → ~32 ticks = 1,6 s para a última; 40 → 3 ticks).

**Movimento (`MovementSystem`).** Unidades processadas por ordem de ID. Para cada passo, se a célula seguinte:
1. ficou intransitável → novo pedido de caminho (`repaths_static`);
2. está livre → reserva e avança;
3. está ocupada → tenta, por ordem:

| # | Regra | Efeito |
|---|---|---|
| a | Ocupante **parado** (sem ordem) | É empurrado para a minha célula e volta à sua se ninguém a reservou (`pushes`) |
| b | Ocupante quer a minha célula (frente a frente) | Troca simultânea (`swaps`) |
| c | Ocupante à espera há claramente menos tempo (margem 4 ticks) | Troca por prioridade; o outro recebe `[a minha célula, a dele]` à frente do caminho (`priority_swaps`) — desfaz cadeias de espera |
| d | Nenhuma | Espera. Esperar por quem está a meio de um passo **não conta**. Após 8 esperas contadas (0,4 s) → desvio com a célula bloqueada como `avoid`; o desvio é recusado se for > 2× o resto do caminho + 8 (`repaths`) |

Após **100 ticks** (5 s) sem progresso: se estiver a ≤ 2 células (Chebyshev) do destino, **assenta** ali (`settled_near`, conta como chegada);
caso contrário desiste e emite `unit_stuck` (`give_ups`).

**Estados** (`Entity.State`, derivados pelo `UnitBehaviourSystem` a partir da `Locomotion`): `IDLE`, `MOVING` (inclui à espera de caminho),
`WAITING` (bloqueada). A `Locomotion` (`IDLE`, `PATH_PENDING`, `FOLLOWING`, `WAITING`) é o componente reutilizável por qualquer `UnitDef`
— soldados, arqueiros e cavalaria usam o mesmo sistema mudando só `speed`/`movement_class` nos dados (teste "faster unit type").

## 6. Ordens e destinos de grupo
- `MoveCommand(unit_ids, target, queued)` / `StopCommand(unit_ids)` → `MoveOrderHandler` (Formations), registado no `CommandProcessor`
  (ADR-020). Unidades de outro jogador são ignoradas; ordens com Shift ficam em `queued_targets` (máx. 16).
- `DestinationPlanner.plan` (formação **Compacta** implícita):
  1. agrupa as unidades por região; cada grupo procura células perto do alvo **na sua região** (tabela de *offsets* raio 24 ordenada por
     (d², y, x); anel a anel para lá disso);
  2. uma célula candidata não pode estar reservada como destino nem ocupada por uma unidade parada de fora do grupo;
  3. *slots* e unidades são ordenados ao longo da direção de marcha (centroide → alvo), com desempate perpendicular: **quem vai à frente
     fica com o lado de lá** — evita que as primeiras a chegar bloqueiem as seguintes (20 unidades: 638 → 566 ticks quando introduzido);
  4. se não houver *slots* para todos, ficam com eles as unidades mais próximas.
- Chegada: liberta a reserva de destino e passa à ordem seguinte em fila (evento `unit_arrived`).

## 7. Formações com forma (proposta, não implementada)
Mantém-se o plano: `FormationDef` gera *slots* relativos orientados pela direção final; ordem por classe (corpo-a-corpo à frente,
distância atrás, cerco na retaguarda); grupo à velocidade da unidade mais lenta; caminho do líder partilhado com *offsets*.
O `DestinationPlanner` já é o ponto de extensão (devolve `id → célula`). Formações: Linha, Caixa, Dispersa, Coluna, Compacta (implementada).

## 8. Casos especiais (proposta)
- **Portões:** vista de solidez por jogador — decidir no M4 com medição.
- **Construção sobre unidades:** colocar um edifício expulsa unidades próprias do footprint; colocação inválida com inimigos.
  Hoje os obstáculos podem ser colocados por cima de unidades (só debug/testes); a unidade sai pelo `start` aceite pelo `NavGrid`.
- **Florestas cortadas, recolha, ataque a edifícios:** célula adjacente livre mais próxima (reutiliza `find_slots`).

## 9. Diferido conscientemente (com gatilho)
| Item | Porquê não agora | Gatilho |
|---|---|---|
| *String pulling* / movimento contínuo | Ocupação por célula exige passos célula-a-célula; o aspeto em ziguezague é aceitável em 8 direções | Feedback visual de playtest |
| Caminho partilhado por grupo / flow field | 1 A* por unidade custa 0,1–0,3 ms; repaths ≈ metade do trabalho de A* | Tick p95 > orçamento com 250+ unidades (§10) |
| Velocidade de grupo, formações com forma | Fora do brief; precisa de mais de um tipo de unidade | Fase de formações (M3) |
| *Clearance* para unidades grandes (T-05) | Só há unidades 1×1 | Cerco/cavalaria grande |
| Portões por jogador | Sem muralhas | M4 |

## 10. Testes e desempenho
**Cenários** (`tests/scenario/navigation/test_movement_scenarios.gd`, mapas definidos por linhas de texto em `NavFixture`, invariantes de
ocupação verificados a cada tick):

| Cenário | Resultado |
|---|---|
| Terreno aberto; obstáculos (parede + árvores) | Chega pelo caminho ótimo; contorna |
| 20 unidades para o mesmo ponto | 612 ticks, 0 desistências, destinos distintos |
| Grupos a cruzar em sentidos opostos; frente a frente num corredor de 1 célula; corredor com unidades paradas | Todas chegam (trocas/empurrões) |
| **40 unidades por passagem de 2 células** | Todas atravessam: 901 ticks = **2,42×** o tempo ideal da unidade mais lenta sem tráfego (372). Critério original ≤ 2× **não cumprido**; o teste exige < 3× |
| Destino inacessível (ilha); unidade cercada; célula de destino bloqueada | Ponto alcançável mais próximo na região, 0 A* falhados; a cercada fica onde está |
| Obstáculo dinâmico no caminho; destino bloqueado depois da ordem | Repath e novo destino |
| Ordens em fila + Stop; ordens para unidades de outro jogador | Fila respeitada; ignoradas |
| Unidade mais rápida (outra `UnitDef`) | Mesmo sistema |
| Determinismo + gravar/carregar a meio | Hash igual entre duas execuções e após *reload* nos ticks 0, 2 e 60 |

Critério "20 cenários fixos em `tests/fixtures/maps/nav_*.tres`": há 15 cenários com mapas em código (mais legíveis num diff); mapas `.tres`
só quando houver um formato de mapa feito à mão (F0.3).

**Benchmark de simulação** (`tests/performance/bench_units.gd`, continental 160², semente 2024, 600 ticks = 30 s de jogo, orçamento 16;
"dispersos" = 10 grupos com novos destinos a cada 5 s; "massa" = todos para o mesmo ponto; CPU do contentor de desenvolvimento):

| Cenário | Unid. | Tick médio | p95 | máx | Caminhos | A* médio / máx | Repaths | Desist. |
|---|---|---|---|---|---|---|---|---|
| dispersos | 100 | 0,69 ms | 2,16 ms | 11,3 ms | 751 | 0,22 / 1,2 ms | 151 | 0 |
| massa | 100 | 0,44 ms | 0,64 ms | 3,4 ms | 256 | 0,08 / 0,2 ms | 156 | 0 |
| dispersos | 250 | 2,48 ms | 8,12 ms | 22,3 ms | 2 390 | 0,34 / 5,0 ms | 897 | 0 |
| massa | 250 | 1,37 ms | 2,31 ms | 11,3 ms | 1 080 | 0,16 / 0,6 ms | 831 | 0 |
| dispersos | 500 | 4,32 ms | 10,25 ms | 29,3 ms | 5 754 | 0,23 / 7,0 ms | 2 778 | 0 |
| massa | 500 | 2,67 ms | 4,13 ms | 14,5 ms | 2 882 | 0,12 / 0,8 ms | 2 383 | 1 |

Leitura face aos orçamentos (TECHNICAL_ARCHITECTURE §12): MVP 100 → p95 ≤ 5 ms **cumprido**; VS 250 → p95 ≤ 8 ms **no limite**
(8,1 ms em "dispersos", o pior caso com reordens constantes); v1.0 500 → p95 ≤ 12 ms **cumprido** (10,3 ms). O tick máximo (até 29 ms)
ocorre nos ticks de ordem (16 A* + planeamento); com 4 ticks por frame no máximo é absorvido, mas é o primeiro alvo de otimização.
Orçamento 8 vs 32 (500 dispersos): p95 7,5 vs 13,4 ms, máx 15,7 vs 44,2 ms → 16 é o compromisso entre latência e picos.

**Benchmark de vistas** (`tests/performance/bench_unit_view.gd`, flat 96², 180 frames):

| Unidades | Nós | `refresh` headless | `refresh` llvmpipe 1080p | Frame llvmpipe 1080p |
|---|---|---|---|---|
| 100 | 108 | 0,23 ms | 0,31 ms | 24,4 ms |
| 250 | 258 | 0,57 ms | 0,70 ms | 30,6 ms |
| 500 | 508 | 1,06 ms | 1,32 ms | 37,5 ms |

O frame em llvmpipe (renderização por software) só serve de tendência; S4b em hardware de referência continua pendente (T-12).

## 11. Debug
Overlays (também no painel "Mundo (debug)"): **F5** caminhos ativos e destinos · **F6** reservas (ocupação de unidades e destinos) ·
**F7** regiões (cor por região). Painel: gerar N aldeões no centro da vista e contadores (unidades, tick médio/máx, caminhos calculados,
pedidos em fila, ms médio de A*, desistências), atualizados 4×/s. Eventos `unit_stuck` e `command_rejected` vão para o `Log` em nível
`debug` (são resultados esperados em stress, não erros); a UI de feedback ao jogador chega com o HUD final.

## 12. Evolução prevista (só se as medições o justificarem)
1. Caminho partilhado por grupo (líder + *offsets*) e/ou flow fields para grupos grandes com o mesmo destino (> 60 unidades).
2. Reduzir repaths (desvio local de 1–2 células antes de um A* completo).
3. HPA* para mapas > 192².
4. GDExtension C++ para o `MovementSystem` se o p95 com 500 unidades exceder o orçamento no PC de referência.
