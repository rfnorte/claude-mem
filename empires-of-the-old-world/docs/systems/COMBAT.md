# Combate

Estado: **implementado na F5 (F1★d)** — núcleo de combate, produção militar, morte e destruição.
Módulos: `scripts/combat/` (simulação), `scripts/production/` (produção), vistas em `scripts/presentation/`.
Valores numéricos: GAME_BALANCE.md §3–4. Decisões: TECHNICAL_ARCHITECTURE §14 (ADR-030 a ADR-039).

## 1. Objetivos
- Counters claros e previsíveis (P2, P4): o jogador percebe porque ganhou ou perdeu um combate.
- Lógica totalmente independente das animações (a vista segue a simulação através de eventos).
- Escalável: 500 unidades em combate simultâneo dentro do orçamento de tick (medido, §10).

## 2. Modelo de dano (implementado — `DamageCalculator`)
```
dano_bruto = max(0, atk_melee − arm_melee) + max(0, atk_pierce − arm_pierce)
           + Σ bónus[tag]   (para cada tag do alvo presente em attack_bonus do atacante)
dano_final = max(1, round(dano_bruto × mult))
área:      mult = 1 − 0,5 × clamp(d / raio)   (centro 100%, borda 50%)
```
- Função pura, sem estado; testada com tabela de casos (`test_damage_calculator.gd`).
- Classes de armadura são **tags** nas defs: `infantry`, `spear`, `shock`, `archer`, `skirmisher`, `ranged`,
  `cavalry`, `light_cavalry`, `heavy_cavalry`, `siege`, `building` (por defeito em `BuildingDef.tags`).
- Edifícios usam `armor_melee`/`armor_pierce` próprios; o dano vai para `Building.damage` (HP = HP construído − dano).

## 3. Ciclo de ataque (por unidade — `CombatSystem`, passo depois do Movement)
```
Inativa ─(scan 5 Hz)─► Alvo ─► Perseguição (Navigator) ─► Em alcance? ─sim─► Windup ─► Impacto
   ▲                                                                              │
   └──── alvo morto / fugiu / trela ◄──────────── Cooldown ◄──────────────────────┘
```
- Tempos em **ticks** (determinismo inteiro): `windup = max(1, round(attack_windup / 0,05))`;
  `cooldown = max(windup + 1, round(attack_cooldown / 0,05))`, contado desde o **início** do ataque.
- Evento `attack_started {unit, target_unit, target_building, impact_ticks}` → a vista faz a "investida" até ao impacto.
- Se o alvo sair do alcance durante o *windup*: corpo-a-corpo **cancela** e persegue; à distância **dispara** na mesma (o projétil pode falhar).
- O ataque pode começar durante o último passo de aproximação (quem chega não fica um *windup* atrás de quem espera).
- **Golpes simultâneos** (ADR-031): uma unidade morta mais cedo no mesmo tick ainda desfere o golpe devido nesse tick
  (`_last_blow`) — sem vantagem pelo id/ordem de processamento. Mortes e destruições são recolhidas e processadas no fim do passo.

### Alcances
| Caso | Regra |
|---|---|
| Corpo-a-corpo vs unidade | distância entre centros ≤ 1,5 célula (vizinhas, incluindo diagonal) |
| À distância vs unidade | distância ≤ `attack_range` + 0,5 e ≥ `attack_min_range` |
| Qualquer vs edifício | distância ao ponto mais próximo do *footprint* ≤ 1,0 (corpo-a-corpo) ou ≤ `attack_range` |

## 4. Aquisição de alvos, perseguição e recuo
- **5 Hz** por *buckets* de id (`(tick + id) % 4 == 0`); só unidades **inativas** com `auto_attack` (sem trabalho, sem movimento).
  Aldeões não adquirem sozinhos (`auto_attack = false`) mas respondem a ordens.
- Grelha espacial própria (`SpatialIndex`, blocos 4×4 reconstruídos por tick) — nunca se iteram todas as entidades.
- Prioridade: (1) **último atacante** se a ≤ visão + 4; (2) **inimigo mais próximo** em visão (empate → menor id);
  (3) **pedido de ajuda**: atacante de um aliado próximo (ADR-032); (4) **edifício inimigo** mais próximo em visão.
  O dono 0 (natureza/animais) nunca é alvo automático.
- **Histerese:** um alvo automático mantém-se até morrer, fugir (> visão + 2), ficar dentro do alcance mínimo ou a trela partir.
  Só é trocado (em ticks de scan) por um inimigo **já em alcance** quando o atual não está. Alvos **ordenados** nunca são trocados.
- **Perseguição:** `order_approach` para a célula do alvo (ou o retângulo do edifício), re-ordenada a cada 10 ticks se o alvo mudou de célula;
  se a aproximação falhar (multidão) → `order_move` para a célula do alvo (fica em fila atrás dos outros).
- **Trela** (`GameRules.combat_leash` = 8 células, ADR-033): um combate automático que arraste a unidade para lá da trela termina num
  regresso ao ponto de partida (estado RETREATING com âncora). O regresso é **interrompível**: atingida a caminho, a unidade vira-se e combate (nova âncora).
- **Ordem Recuar** (`RetreatCommand`, tecla R): vai para o edifício próprio concluído mais próximo e **ignora inimigos** até chegar.
- Ainda não existem posturas nem ataque-movimento (§11).

## 5. Projéteis (`ProjectileList`, gravados no `World`)
- Projéteis de simulação leves, sem física; velocidade = `projectile_speed × 0,05` células/tick.
- **Alvo único:** o projétil persegue o alvo (*homing*, ADR-030) e acerta se o alvo estiver a ≤ 0,75 do ponto de mira à chegada;
  um alvo morto entretanto → falha. O dano vem da def do atirador (conta mesmo que este tenha morrido).
- **Área** (catapulta): voa para um ponto fixo; atinge **todas** as unidades e edifícios no raio, **incluindo os próprios** (fogo amigo);
  por isso a catapulta tem alcance mínimo 2 (não se atinge a si própria).
- A vista desenha o arco (só visual): seta como traço claro, pedra como círculo; o impacto de área deixa uma elipse 2:1.

## 6. Edifícios em combate
- Alvos com HP e armaduras próprias; ataques contra edifícios em construção reduzem o HP construído.
- Destruição: evento `building_destroyed {building, def, owner, origin}`, objeto do mapa removido (células libertadas),
  **fila de produção perdida** (sem reembolso). A vista deixa entulho que desvanece em 12 s.
- Ainda não há edifícios defensivos, guarnição nem fogo visual (fases seguintes).

## 7. Morte e limpeza
- HP ≤ 0 → `unit_died {unit, def, owner, cell, position, killer}` no fim do passo de combate; ocupação libertada no mesmo tick;
  ids nunca reutilizados. A carga de um aldeão morto perde-se.
- Animal caçável morto em combate (soldados) → deixa o `harvest_obstacle` (carcaça), recolhível como qualquer fonte.
  A caça pelos aldeões continua a converter o animal sem combate (ADR-026, mantido até haver fuga/dano na caça).
- A vista deixa o corpo caído, escurecido e não selecionável, a desvanecer em 3 s (só apresentação, não gravado).

## 8. Produção militar (`scripts/production/`)
| Regra | Valor |
|---|---|
| Custo | Pago ao **enfileirar**; cancelar devolve **100%** |
| Fila | Máx. `GameRules.production_queue_max` = 5 por edifício; a primeira unidade progride |
| Tempo | `ticks = max(1, ceil(train_time / 0,05))` (`Building.ticks_to_train`) |
| Saída | Célula livre a sul do edifício (frente para a câmara); depois anda até ao ponto de reunião, se definido |
| Bloqueio | Sem população ou sem espaço → espera terminada; evento `production_blocked {reason}` **uma vez** por espera |
| Comandos | `TrainUnitCommand`, `CancelTrainCommand` (por posição na fila), `SetRallyPointCommand` |

Edifícios: Quartel (infantaria), Campo de tiro (arqueiros e, desde a F10, arqueiro montado e toxotes), Estábulo (cavalaria), Oficina de
cerco (aríete, catapulta) — GAME_BALANCE §3.3–3.4. As unidades exclusivas treinam-se também num edifício comum (Escaldo no Quartel, Estafeta
no Estábulo, Bomba trovão na Oficina), para que a civilização as tenha sem o edifício exclusivo.

### 8.1 Unidades de apoio e reforços (F10, ADR-068)
| Campo da `UnitDef` (grupo *Support*) | Efeito | Exemplo |
|---|---|---|
| `aura_radius`, `aura_tags`, `aura_attack` | Aliados com uma das tags (todas se vazio) a ≤ raio: +N ataque corpo a corpo | Escaldo: 4 células, infantaria, +1 |
| `aura_radius`, `aura_speed` | Aliados a ≤ raio: velocidade × (1 + N) | Estafeta do *yam*: 4 células, +10% |
| `fortified_range`, `fortified_radius` | A própria unidade: +N alcance a ≤ raio de um edifício próprio concluído com a tag `fortification` | Toxotes: +1 a 4 células |

- O `AuraSystem` corre depois do `CombatSystem` a cada 4 ticks: repõe os reforços e aplica o **máximo** de cada fonte (não acumula).
- Os reforços vivem no `Combat` da unidade (`boost_attack`, `boost_speed`, `boost_range`, gravação v7) e entram no `DamageCalculator`
  (`extra_melee`), no `TargetFinder` (`unit_reach`/`building_reach` com bónus) e no `MovementSystem`.
- Uma unidade sem ataque (`auto_attack = false`, `attacks_units = false`) não adquire alvos nem é escolhida pela IA (T-44).
- O painel de seleção mostra "+N" no ataque, no alcance e na velocidade, e um *chip* de aura para as unidades de apoio.

## 9. Interface e legibilidade
| Elemento | Comportamento |
|---|---|
| Ordem contextual | Clique direito: unidade inimiga → Atacar; animal → Caçar (aldeões) ou Atacar (soldados); edifício inimigo → Atacar (aríetes só edifícios); edifício de produção selecionado → ponto de reunião |
| Cor de equipa | Shader de paleta (`team_colour.gdshader`): a rampa azul do atlas é repintada com a cor do dono; um material partilhado por jogador (ADR-038) |
| Barras de PV | Seleção + tudo o que foi atingido nos últimos 3 s; preenchimento verde/amarelo/vermelho, moldura na cor da equipa |
| Alvos | Parênteses vermelhos (elipse 2:1) sob cada alvo da seleção; linhas só com ≤ 4 unidades selecionadas (evita leque ilegível) |
| Golpe | Clarão vermelho 0,15 s no atingido; investida de 3 px (1,2 px à distância) do atacante até ao impacto |
| Painel de seleção | Unidade: PV, ataque corpo-a-corpo/distância e cadência, armadura, alcance (e mínimo), área, bónus por tag, alvo. Grupo: composição por tipo. Edifício: PV, armadura, fila |
| Painel de comandos | Unidades: Parar, Recuar. Edifício de produção: botão por unidade (custo, tempo; desativado sem recursos ou com fila cheia), fila com progresso; clicar numa posição cancela |
| Mensagens | Edifício destruído; produção parada (população/espaço); recusas (`queue_full`, `no_attackers`, `no_shelter`…) |

## 10. Desempenho (medido — `tests/performance/bench_combat.gd`, `bench_unit_view.gd -- --battle`)
| Unidades (2 exércitos mistos) | Tick médio | p95 | Máx | CombatSystem |
|---|---|---|---|---|
| 100 | 0,73 ms | 1,29 ms | 6,3 ms | 0,45 ms |
| 250 | 3,15 ms | 4,93 ms | 13,9 ms | 2,08 ms |
| 500 | 8,29 ms | 11,51 ms | 24,8 ms | 5,88 ms |

- Dentro dos orçamentos p95 (§12: 5 / 8 / 12 ms). O máximo é o tick 1 (todas as ordens de ataque ao mesmo tempo → pedidos de caminho).
- A aquisição é ≈ 55% do custo do `CombatSystem` (T-18). Vistas em batalha (500, headless): `refresh` 1,6–1,8 ms/frame.

## 11. Previsto (fora da F5)
- Posturas (Agressiva, Defensiva, Manter posição, Passiva) e ataque-movimento.
- Edifícios defensivos, guarnição, fogo em edifícios danificados, muralhas.
- Pontuação de alvos por prioridade de classe em dados; mira antecipada por tecnologia.
- Catálogo fechado de efeitos especiais (`EffectDef`): `low_hp_bonus`, `loot_on_destroy`, `area_vs_tag`. (`aura_stat` e `range_near_tag`
  ficaram como campos de dados da `UnitDef` na F10 — §8.1.)
  Novos efeitos exigem revisão técnica; não se escreve código por civilização.
- Animações de ataque/morte desenhadas (hoje: investida e corpo rodado).

## 12. Testes
| Teste | Critério | Estado |
|---|---|---|
| `DamageCalculator` — tabela de casos | Valores exatos | ✔ `test_damage_calculator.gd` |
| Duelos 1v1 por par de classes | Nº de golpes previsto | ✔ `test_counters.gd` (5 duelos) |
| **Counters** com orçamento igual (600) dos dois lados | Counter vence com ≥ 40% sobrevivente | ✔ 9 pares ✔✔, dos dois lados do mapa |
| Espelhos corpo-a-corpo | Sem vantagem pelo lado/id (≤ 50% de diferença) | ✔ |
| Aquisição, histerese, trela, recuo, ajuda, golpe simultâneo | Comportamento exato | ✔ `test_combat_behaviour.gd` |
| Projéteis: acerto, falha, área, fogo amigo | Comportamento exato | ✔ |
| Batalhas em grupo, colisões (nunca 2 unidades numa célula), destruição | Invariantes | ✔ `test_battles_and_destruction.gd` |
| Produção: fila, custos, cancelamento, bloqueio, ponto de reunião | Valores exatos | ✔ `test_production.gd` |
| Determinismo e gravação v3 a meio de uma batalha | Hash igual | ✔ |
| Interface: atacar, treinar, cancelar, reunião, recuar, barras, corpos, cor de equipa | Na cena real | ✔ `test_combat_session.gd` |
| Benchmark 100–500 em combate | p95 no orçamento | ✔ §10 |
