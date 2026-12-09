# Civilizações e tecnologia

Estado: **implementado na F6 (F1★e)**: quatro civilizações, quatro eras, investigação e regressão de balanceamento.
Módulos:
- `scripts/defs/`: `CivilizationDef`, `TechDef`, `AgeDef`, `ModifierDef`, `EffectDef` e `ModifierMath`.
- `scripts/world/`: `PlayerStats`, `PlayerProgress`, `TechTree` e `WorldCodec`.
- `scripts/technology/`: `ResearchOrderHandler` e `ResearchSystem`.
- UI: `ui/scripts/{tech_texts,tech_tree_panel}.gd`.

Valores numéricos em GAME_BALANCE.md §2.4, §3.3, §5–7 e §9. Decisões em TECHNICAL_ARCHITECTURE §14 (ADR-040 a ADR-048).
Design em GDD §7–8; as adaptações de âmbito estão no §8 deste documento.

## 1. Objetivos
- **Assimetria em dados.** Cada civilização é um `CivilizationDef` (`data/civilizations/<civ>/civilization.tres`) com:
  - bónus (modificadores e efeitos);
  - unidade, edifício e tecnologias exclusivos;
  - lacunas;
  - arquitetura.
  Não existe código específico por civilização: o lint e a revisão verificam-no.
- **Valores efetivos previsíveis.** O valor de um stat não depende da ordem em que os bónus foram obtidos (§5).
- **Balanceamento protegido.**
  - Uma fotografia de todos os números efetivos e de cenários de referência (§9) falha perante qualquer diferença não intencional.
  - A atualização da fotografia é sempre um passo explícito.

## 2. As quatro civilizações

| | Bizantinos | Vikings | Mongóis | Chineses |
|---|---|---|---|---|
| Lema | "Muralhas, ouro e disciplina." | "O mar é estrada, a costa é saque." | "Onde pasta o cavalo, chega o império." | "Mil anos de registos, um só mandato." |
| Bónus económico | Ouro +10% (aldeões) | Madeira +10% (aldeões) | Casas −50% madeira; edifícios militares construídos 25% mais depressa | Aldeões treinados 13% mais depressa (tempo × 0,87); campos +15% comida |
| Bónus militar | Paço da Vila e fortificações +20% HP; tecnologias da forja −15% custo | Infantaria +10% velocidade; **Saque**: destruir um edifício inimigo rende 10% do seu custo | Cavalaria +10% velocidade | Cerco +15% HP |
| Penalização | — | — | Campos −10% comida | — |
| Unidade exclusiva (Império) | **Escutato** (Quartel) | **Ulfhednar** (Quartel) | **Cavaleiro da estepe** (Campo de tiro) | **Alabardeiro ji** (Quartel) |
| Unidade especial (F10) | **Toxotes** (Campo de tiro; +1 alcance junto de fortificações) | **Escaldo** (Quartel/Salão do Jarl; aura +1 ataque à infantaria) | **Estafeta do *yam*** (Estábulo/Ordu; visão 11, aura +10% velocidade) | **Bomba trovão** (Oficina/Academia Hanlin; cerco de pólvora com área) |
| Edifício exclusivo (Expansão) | **Hipódromo**: estábulo que treina 20% mais depressa (`work_rate` 1,2) | **Salão do Jarl**: +10 população, 1600 HP, treina Peões | **Ordu**: 100 M, 30 s, treina Batedores e é depósito de comida | **Academia Hanlin**: forja que investiga 15% mais depressa (`work_rate` 1,15) |
| Tecnologias exclusivas | Fogo líquido (catapulta/onagro +25% ataque); Hiperpiro (tecnologias, exceto eras, −15% ouro) | Juramento de sangue (infantaria +15 HP); Expedições (aldeões +10% velocidade) | Arcos compostos (arqueiros montados +1 alcance); Engenheiros conquistados (cerco −20% custo) | Exames keju (tecnologias económicas −20% tempo); Fórmulas do Wujing (cerco +20% ataque) |
| Lacunas | Besteiro pesado, Ginete | Cavaleiro couraçado, Onagro | Guarda veterana, Armadura lamelar | Cavaleiro couraçado, Arqueiro montado veterano (F10; era Dardeiro veterano) |
| Arquitetura | Bizantina: reboco claro, telha, cúpula | Nórdica: madeira escura, empena de colmo | Estepe: feltro branco, tenda circular | Chinesa: parede vermelha, telhado em pagode |

Notas:
- **Sem civilização** (`civ_id` vazio):
  - é o jogador neutro dos testes e as gravações anteriores à v4;
  - roster comum, sem bónus nem conteúdo exclusivo, arquitetura genérica.
- **Lacunas.** Uma lacuna numa melhoria de linha fecha também as seguintes: sem Sargentos não há Guarda veterana; sem Armadura lamelar a linha de armaduras de infantaria para na Cota de malha (`TechTree.is_disabled` segue os pré-requisitos).
- **Conteúdo exclusivo.** Os edifícios e tecnologias exclusivos têm `civ` preenchido. As unidades exclusivas também, e são treinadas em edifícios comuns: a lista do edifício inclui-as, e o `TechTree` esconde-as a quem não é dono.

## 3. Eras, árvore tecnológica e investigação

### 3.1 Eras (`data/ages/`, `AgeDef extends TechDef`)
| Era | Índice | Investigada em | Custo | Tempo | Requisito |
|---|---|---|---|---|---|
| Fundação | 1 | — (início) | — | — | — |
| Expansão | 2 | Paço da Vila | 450 C · 50 O | 60 s | 2 edifícios distintos da Fundação concluídos |
| Império | 3 | Paço da Vila | 750 C · 250 O | 110 s | 2 edifícios distintos da Expansão |
| Hegemonia | 4 | Paço da Vila | 1000 C · 150 P · 700 O | 150 s | 1 edifício do Império |

- **Edifícios que contam.** `TechTree.age_buildings` conta os tipos distintos de edifícios concluídos da era atual com `counts_for_age`. Casa, Campo e Paço da Vila não contam.
  - Exemplo: Paço da Vila + Quartel + Moinho dá 2 tipos, o que basta para a Expansão.
- **Investigação da era.** Investigar a era ocupa a fila do Paço da Vila, por isso não se treinam aldeões nesse Paço enquanto dura (trade-off P2 do GDD §7).
- **Conclusão.** Ao concluir, `player.age` sobe e o evento `age_reached` mostra uma mensagem no HUD.
- **O que exige era.**
  - Cada unidade, edifício e tecnologia tem `age` (era mínima).
  - Unidades e edifícios da Expansão: Lanceiro, Arqueiro, Dardeiro, Batedor, Campo de tiro, Estábulo e Forja.
  - Do Império: Cavaleiro, cerco e Oficina de cerco.

### 3.2 Tecnologias (`data/technologies/`, 34 tecnologias)
- **Tipos.** Há tecnologias de modificadores (economia, forja, exclusivas) e **melhorias de linha** (efeito `UPGRADE_UNIT`, §4.2):
  | Linha | Melhorias |
  |---|---|
  | Peão | Sargento → Guarda veterano |
  | Lanceiro | Piqueiro |
  | Arqueiro | Besteiro → Besteiro pesado |
  | Dardeiro | Dardeiro veterano |
  | Batedor | Ginete |
  | Cavaleiro | Cavaleiro couraçado |
  | Aríete | Aríete reforçado |
  | Catapulta | Onagro |
- **Onde se investigam.** Em `BuildingDef.researches`. As melhorias de linha investigam-se no edifício que treina a linha; as económicas, no depósito respetivo ou no Paço da Vila.
- **Pré-requisitos e tags.** Os pré-requisitos ficam em `TechDef.prerequisites`. As tags (`economy`, `smithing`, `age`) servem de alvo aos bónus (p. ex. Hiperpiro reduz o ouro de todas as tecnologias **exceto** as com a tag `age`, via `exclude_tags`).

### 3.3 Ordem de investigação (`ResearchCommand` → `ResearchOrderHandler`)
1. O edifício é do jogador, está concluído e lista a tecnologia.
2. `TechTree.tech_status` devolve OK ou o **primeiro** motivo de recusa, por esta ordem:
   | Motivo | Significado |
   |---|---|
   | `other_civilization` | Conteúdo de outra civilização |
   | `disabled` | Lacuna da árvore |
   | `researched` | Já investigada |
   | `queued` | Já está numa fila |
   | `age` | Exige uma era mais avançada |
   | `prerequisite` | Falta um pré-requisito |
   | `buildings` | Faltam edifícios para a era |
   | `unknown` | Tecnologia inexistente |
3. Paga-se o **custo efetivo** do jogador (com bónus) ao enfileirar. O valor pago fica no item da fila (`paid`), e cancelar devolve exatamente esse valor.
4. **Fila partilhada (ADR-041).** A investigação entra na fila de produção do edifício (máx. 5), ao lado das unidades.
   - O `ResearchSystem` (passo 2 do tick) avança só itens de tecnologia à cabeça da fila; o `ProductionSystem` (passo 3), só unidades.
   - Duração: `ticks_to_research = ceil(research_time × 20 / work_rate)`.
5. **Conclusão** (`ResearchSystem.complete`):
   - a tecnologia entra em `player.researched` (ordem de conclusão);
   - as defs efetivas são reconstruídas e o jogador é re-apontado (§5);
   - o evento é `tech_researched` ou `age_reached`.

As mesmas consultas (`unit_status`, `building_status`, `trainable_at`, `researchable_at`) servem os handlers de treino e construção e a UI.
O motivo de recusa aparece no tooltip dos botões desativados (`TechTexts`).

## 4. Catálogo de modificadores e efeitos

### 4.1 `ModifierDef` (stats)
- **Campos.**
  - `kind`: `unit`, `building` ou `tech` (as eras incluídas).
  - Alvo: `target_ids` **ou** `target_tags`; os dois vazios aplicam a todas as defs do tipo.
  - `exclude_tags`: p. ex. `ranged` num bónus corpo a corpo.
  - `stat`: qualquer propriedade numérica ou dicionário da def.
  - `key`: a entrada de um dicionário; vazio aplica a todas as existentes.
  - `op` e `value`.
- **Validação dos dados.** `ModifierMath.is_valid_stat` garante que o stat existe (teste de dados).

Stats usados no conteúdo atual:

| Kind | Stat | Exemplo |
|---|---|---|
| unit | `max_hp`, `speed`, `attack_melee`, `attack_pierce`, `attack_range`, `armor_melee`, `armor_pierce`, `train_time`, `cost[k]`, `carry_capacity` | Cota de malha: infantaria +1/+1 |
| unit | `gather_bonus[recurso]` (novo, multiplicador por recurso) | Machados de ferro: madeira ×1,15 |
| building | `max_hp`, `build_time`, `cost[k]`, `resource_amount`, `gather_rate` | Mongóis: Casa madeira ×0,5 |
| tech | `cost[k]`, `research_time` | Forja bizantina ×0,85 |

### 4.2 `EffectDef` (catálogo fechado)
Os comportamentos que não são stats são **efeitos** de um catálogo fechado.
Cada efeito é implementado **uma vez** no módulo dono do comportamento. Um tipo novo exige revisão técnica e atualização desta tabela.

| Tipo | Parâmetros | Implementação | Uso |
|---|---|---|---|
| `PLUNDER` | `value` (fração do custo) | `CombatResolver._plunder`: quem dá o golpe final num edifício **inimigo** recebe `floor(custo × value)` de cada recurso; evento `plundered` | Vikings (0,1) |
| `UPGRADE_UNIT` | `from_id`, `to_id` | `PlayerStats`/`PlayerProgress`: as unidades vivas e as filas passam para a nova def (dano sofrido mantido); o edifício passa a treinar a nova | Melhorias de linha |

### 4.3 Campos de def novos (dados, não efeitos)
| Def | Campo | Uso |
|---|---|---|
| `UnitDef` | `low_hp_attack_bonus` | Fúria: ataque × (1 + valor) abaixo de 50% HP (`DamageCalculator.strike_multiplier`): Ulfhednar 0,25 |
| `UnitDef` / `BuildingDef` | `age`, `civ` | Era mínima e dono do conteúdo exclusivo |
| `UnitDef` | `gather_bonus: Dictionary` | Multiplicador de recolha por recurso, alvo dos bónus |
| `BuildingDef` | `work_rate` | Ritmo de treino e investigação do edifício (Hipódromo 1,2; Academia 1,15) |
| `BuildingDef` | `counts_for_age`, `researches` | Requisito de era; tecnologias oferecidas |

## 5. Defs efetivas por jogador (ADR-040)
- **Regra de combinação** (`ModifierMath.combine`), para cada (def, stat, entrada):
  ```
  valor = (último SET, senão base) + Σ ADD, depois × Π MUL
  ```
  - Os stats inteiros são arredondados ao inteiro mais próximo, nunca abaixo de 0.
  - O resultado não depende da ordem em que os bónus foram obtidos (teste dedicado).
- **`PlayerStats`.**
  - Guarda cópias efetivas das defs de unidades, edifícios e tecnologias do jogador; só copia as defs que algum modificador toca, e as restantes são as defs base partilhadas.
  - É reconstruído por `World.refresh_player` quando a civilização muda (`set_civilization`) ou uma investigação termina.
  - Nunca é gravado: deriva de `civ` + `researched`.
- **`PlayerProgress.repoint`.** Move entidades, edifícios e filas para as novas defs:
  - o HP de uma unidade mantém o **dano** sofrido (um Peão com 40/45 passa a Sargento com 55/60);
  - o HP de um edifício decorre da def.
- **Consultas.** Simulação e UI usam `world.stats_of(owner).unit(id)` / `.building(id)` / `.tech(id)`, nunca as defs base.
  - Os custos, tempos e HP mostrados são os do jogador.
  - A UI calcula tempos com `Building.ticks_for` / `ticks_to_train` (com `work_rate`), sem depender do módulo `technology` (ADR-046).

## 6. Interface
- **Menu principal.** Duas listas, "Civilização" (Bizantinos por defeito) e "Civilização do adversário" (Vikings por defeito), mais "Sem civilização".
  - A escolha vai para o `MapRequest` (`player_civ` / `enemy_civ`).
  - Linha de comandos: `--civ=<nome|id|none>` e `--enemy-civ=…`.
- **Barra superior / painel da era** (canto superior direito): "Bizantinos · Era: Fundação" e o botão **Árvore tecnológica**.
  Abre um painel com lema, bónus, exclusivos, lacunas e tecnologias por era (✓ nas investigadas).
- **Painel de comandos** (edifício próprio selecionado):
  - botões de treino (linha na última melhoria);
  - botões de investigação com custo efetivo · tempo;
  - indisponíveis desativados, com o motivo no tooltip;
  - a fila mostra unidades e tecnologias com o progresso.
  - Os botões de construção também mostram custo efetivo e escondem o que nunca estará disponível (outra civilização, lacuna); o que só depende da era aparece desativado.
- **Mensagens:** tecnologia investigada, nova era, saque com o espólio.
- **Arte.** Os edifícios de cada jogador são desenhados na arquitetura da sua civilização: um atlas por arquitetura, `buildings_<arquitetura>.png`, gerado por `BuildingPlaceholderArt` + `ArchitectureArt` (ART_GUIDELINES §6.3).
  - Unidades exclusivas: 4 atlas novos.
  - A cor de equipa continua a vir do shader de paleta (ADR-038).

## 7. Desempenho (medido — `tests/performance/bench_research.gd`)
| Unidades próprias | Edifícios | `set_civilization` | `refresh_player` (Bizantinos + Forja, 24 defs modificadas) |
|---|---|---|---|
| 0 | 0 | 0,55 ms | 0,84 ms |
| 100 | 4 | 0,70 ms | 0,98 ms |
| 250 | 10 | 0,93 ms | 1,20 ms |
| 500 | 20 | 1,31 ms | 1,59 ms |

- **Custo por evento, não por tick.** O custo só ocorre quando uma investigação termina ou a civilização muda (raro). O `ResearchSystem` custa ≤ 0,04 ms/tick com 500 aldeões.
- **Sem regressão.** `bench_combat` com 500 unidades dá p95 9,8 ms, contra 11,5 ms na F5 (ruído).
- **Fotografia de balanceamento.** `BalanceSnapshot.build()` (5 civilizações × base/completa + 10 cenários) demora ≈ 2,7 s.

## 8. Adaptações face ao GDD §8 (âmbito da F6)
| GDD | Implementado | Porquê |
|---|---|---|
| Unidades especiais (Toxotes, Escaldo, Mensageiro do Yam, Bombarda Trovão) | **F10:** as quatro implementadas (GAME_BALANCE §3.4) com auras e alcance junto de fortificações como dados da `UnitDef` (COMBAT §8.1, ADR-068) | Antes (F6) adiadas por exigirem efeitos novos |
| Toxotes no "Quartel de Guarda" | Campo de tiro (T-45) | O edifício não existe; o reforço de alcance usa a tag `fortification` (hoje só o Paço) |
| Mensageiro do Yam "revela o mapa" | Visão 11 + aura de velocidade | Sem nevoeiro de guerra (M2) não há o que revelar |
| Bombarda Trovão (pólvora tardia) | Bomba trovão, Era III, área 1,75 | Bombas de pólvora documentadas desde 1126 (HISTORICAL_REFERENCE); o nome "bombarda" sugeria canhão |
| Muralhas/torres/castelos +20% HP (Bizantinos) | Tag `fortification` (+20% HP); hoje só o Paço da Vila a tem | Muralhas e torres não existem; as futuras herdam o bónus pela tag |
| Fogo Grego: torres com dano de área a cerco | Fogo líquido: catapulta/onagro +25% ataque | Sem torres |
| Tesouro Imperial: tecnologias −15% ouro | Hiperpiro: tecnologias −15% ouro, **exceto eras** | Eras mais baratas aceleravam demasiado o jogo bizantino; acumula com −15% da forja |
| Salão Comunal (Vikings) | Salão do Jarl (+10 pop, treina Peões) | Mesmo papel; nome mais específico |
| Lacuna viking "torres −20% HP" | Lacuna Onagro + Cavaleiro couraçado | Sem torres |
| Lacuna mongol "muralhas sem última melhoria" | Lacuna Armadura lamelar (e Guarda veterana) | Sem muralhas |
| Chineses: muralhas −25% pedra | Cerco +15% HP | Sem muralhas |
| Pólvora Refinada (+20% unidades de pólvora) | Fórmulas do Wujing: cerco +20% ataque | Sem pólvora até haver a Bombarda (M4) |
| Lacuna chinesa "Arqueiro montado veterano" | **F10:** Arqueiro montado veterano (como no GDD) | A linha comum de arqueiro montado passou a existir (F6 usava o Dardeiro veterano) |
| Alabardeiro Ji: alcance 1,5 | Corpo a corpo (alcance 0), +18 vs cavalaria, +4 vs arqueiro montado | O alcance 1,5 entre corpo a corpo e à distância exige um modo de ataque novo (adiado) |
| Hegemonia: 2 edifícios do Império | 1 edifício do Império | Só existe a Oficina de cerco (+ exclusivos) no Império |
| Unidades exclusivas no Castelo | Treinadas em edifícios comuns (Quartel / Campo de tiro) | Castelo não existe |

## 9. Testes
| Nível | Ficheiro | O quê |
|---|---|---|
| Unidade | `tests/unit/technology/test_modifier_math.gd` | Combinação ADD/MUL/SET, independência de ordem, entradas de dicionário, arredondamento, alvos por id/tag/exclusão |
| Unidade (dados) | `tests/unit/technology/test_tech_data.gd` | Cadeia de eras, referências válidas, stats existentes, melhorias na mesma linha, cada tecnologia tem edifício, regras de assimetria (GDD §8), traduções |
| Unidade (gravação) | `tests/unit/world/test_world_v4.gd` | Round-trip de civ/era/investigadas/`paid`, recusas, gravação v3 real carregada |
| Cenário | `tests/scenario/technology/test_research.gd` | Requisitos de era, pré-requisitos, fila partilhada, cancelamento, melhorias com feridas, lacunas, conteúdo de outra civ, gravar a meio |
| Cenário | `tests/scenario/technology/test_civilizations.gd` | Cada bónus com valores exatos e só para o dono; ouro ×1,1, aldeão 348 vs 400 ticks, saque, fúria, `work_rate` |
| Cenário (balance) | `tests/scenario/balance/test_balance_regression.gd` | Fotografia completa = `tests/fixtures/balance/balance_snapshot.json` |
| Integração | `tests/integration/app/test_research_session.gd` | Menu → partida com civilizações, barra/era, investigação no painel, árvore, arquitetura |

**Regressão de balanceamento** (`BalanceSnapshot`):
- **O que fotografa.** Para cada civilização (+ sem civilização), em estado base e com **tudo** investigado, todos os números das defs efetivas.
- **Cenários.**
  - Economia: 9 aldeões, 2400 ticks.
  - Batalha: unidade exclusiva contra Cavaleiros de igual custo.
- **Comparação.** Precisão de 0,0001.
- **Mudança intencional:**
  ```
  godot --headless --path . -s res://tests/tools/update_balance_snapshot.gd
  ```
  O comando lista as diferenças (máx. 60) e reescreve o ficheiro dourado; o diff vai no mesmo commit com a justificação em GAME_BALANCE §9.

## 10. Previsto (fora da F6)
- Unidades especiais e os efeitos de que precisam: auras, bónus junto a muralhas, área de pólvora (M4).
- Restantes mudanças por fora do âmbito da F6:
  - visual do Paço da Vila e das Casas por era;
  - Universidade, Castelo, muralhas e torres (com os bónus que hoje só existem como tag);
  - investigação pela IA (AI.md).
- **Re-skin.** Hoje uma mudança de civilização em jogo não volta a pintar os edifícios já desenhados. Só acontece no arranque ou em debug (T-26).
