# Campanha

Estado: **implementado na F1★h (brief "Fase 9 — Historical Campaign")** — capítulo I jogável nas quatro campanhas; capítulos II–IV em preparação.
Módulo: `scripts/campaign/` (L3) · Defs: `scripts/defs/` · Dados: `data/campaigns/`, `data/codex/` · Fontes do conteúdo: `tools/campaigns/` ·
Conteúdo histórico: HISTORICAL_REFERENCE.md §6 · Decisões: ADR-059 a ADR-064 (TECHNICAL_ARCHITECTURE §14).

## 1. Objetivos
- Missões construídas **com dados** (editáveis sem programar), reutilizando economia, construção, combate e IA tal como estão.
- O mundo só muda através de `Command` — a campanha é mais um emissor, como o jogador e a IA (ADR-059).
- Narrativa curta, com personagens identificáveis; objetivos sempre visíveis.
- **Facto, lenda e invenção sempre distinguidos** — nas notas históricas, nas personagens e no Códex.
- Progressão persistente por perfil; gravação a meio da missão com o estado dos triggers.

## 2. Modelo de dados
| Def | Conteúdo |
|---|---|
| `CampaignDef` | `id`, `civ`, ordem, título, protagonista, datas, introdução, desenho do mapa de campanha (`map_seed`, `map_land`, rótulos), `chapters` |
| `ChapterDef` | título, datas, resumo, posição no mapa de campanha, `missions` (vazio = "em preparação") |
| `MissionDef` | título, lugar, data, briefing, epílogo, `map`, `players`, `placements`, `areas`, `start_area`, `characters`, `objectives`, `triggers`, `dialogues`, `history`, `codex_unlocks`, `spawn_scale` por dificuldade, `win_on_primaries`, `lose_on_elimination` |
| `MissionMapDef` + `MapLegendDef` | mapa **desenhado à mão**: uma string por linha, um carácter por célula; a legenda dá o terreno e, opcionalmente, o objeto com origem nessa célula |
| `MissionPlayerDef` | lado da missão: civilização, nome, era, recursos iniciais, IA (`none` = só os triggers a movem, nível fixo, ou `follow` = dificuldade escolhida) |
| `MissionPlacementDef` | unidades (`count` à volta de `cell`) ou edifício (pronto ou fundação), dono, `tag` opcional |
| `MissionAreaDef` | retângulo de células com nome (para condições e ações) |
| `ObjectiveDef` | principal/secundário, texto, visível desde o início?, `complete` (todas as condições) e `fail` (qualquer condição) |
| `TriggerDef` | `conditions` (todas ou qualquer — `match_all`), `actions`, `enabled`, `repeatable` + `cooldown`, `delay` |
| `DialogueDef` / `DialogueLineDef` | sequência de falas (personagem ou narrador), `pause` (pausa a simulação enquanto está aberto) |
| `CharacterDef` | nome, papel, biografia, **estatuto histórico** (facto/tradição/inventado), `unit_tag` do herói no mapa, traços do retrato |
| `HistoryNoteDef` | nota histórica: **`FACT` / `LEGEND` / `CREATIVE`**, título, data, texto, fonte (obrigatória fora de `CREATIVE`) |
| `CodexEntryDef` | artigo do Códex: civ, estatuto, título, corpo, fonte |

As referências às coisas do mapa fazem-se por **etiquetas** (`EntityTags`, gravadas no mundo desde o save v6 — ADR-060):
um *placement* ou um `spawn_units` com `tag` dá esse nome às entidades; condições e ações procuram por etiqueta, nunca por ID fixo.

### 2.1 Catálogo de condições (`ConditionCatalog`, fechado)
| Tipo | Verdadeira quando |
|---|---|
| `time_elapsed` | passaram `value` segundos desde o início da missão |
| `timer_expired` | o temporizador `target` terminou |
| `units_in_area` | o jogador tem `compare value` unidades em `area` |
| `tag_in_area` | membros vivos da etiqueta `target` em `area` (`compare value`) |
| `tag_alive` / `tag_destroyed` | membros vivos da etiqueta (`compare value`) / a etiqueta teve membros e já não tem nenhum |
| `count` | unidades/edifícios do def `target` do jogador (`compare value`) |
| `resource_amount` / `gathered` | stock atual / total recolhido de `target` |
| `tech_researched` / `age_reached` | tecnologia investigada / era ≥ `value` |
| `objective_completed` / `objective_failed` | estado de um objetivo |
| `variable_compare` | variável da missão comparada com `value` |
| `player_eliminated` | o jogador foi eliminado (VictorySystem) |
| `hero_hp_below` | o herói com a etiqueta `target` tem menos de `value` × PV máximos (ou morreu) |
| `trigger_fired` | o trigger `target` já disparou |

### 2.2 Catálogo de ações (`ActionCatalog`, fechado)
| Grupo | Ações | Efeito |
|---|---|---|
| Mundo (via `Command`) | `spawn_units` (com `scaled` pela dificuldade), `give_resources`, `transfer_units`, `attack`, `move_units` | `SpawnUnitsCommand`, `GrantResourcesCommand`, `TransferUnitsCommand`, `AttackCommand`, `MoveCommand` |
| Estado da missão | `reveal_objective`, `complete_objective`, `fail_objective`, `set_variable`, `add_variable`, `start_timer`, `stop_timer`, `enable_trigger`, `disable_trigger`, `unlock_codex`, `victory`, `defeat` | `MissionState` |
| Interface (eventos) | `show_dialogue`, `focus_camera`, `history_event` | `mission_dialogue`, `mission_camera`, `mission_history` |

Os três comandos novos (`spawn_units`, `grant_resources`, `transfer_units`) chamam-se **comandos de cenário**: são aceites apenas com
`Command.player == 0` (cenário — jogadores e IA nunca o podem usar) e são tratados por `ScenarioOrderHandler` (`scripts/production/`).
`play_sound/music`, `reveal_area` e `ai_directive` ficam para quando existirem áudio, nevoeiro de guerra e diretivas de IA (ver §8).

### 2.3 Sem *escape hatch*
O plano original previa um `MissionScript` em GDScript para casos excecionais. **Não foi necessário**: as quatro missões usam apenas o catálogo.
A regra mantém-se — lógica que duas missões precisem passa a condição/ação do catálogo, com teste.

## 3. Execução
- **`MissionStart`** (`scripts/app/`) — preparação, não comandos, tal como `MatchStart` na Batalha Livre:
  1. constrói o mapa desenhado (`MissionMapBuilder`);
  2. configura os lados (civ, era, stock, IA);
  3. coloca as entidades iniciais (com etiquetas);
  4. regista o `MissionRunner` como passo 11 do tick.
  Os problemas de dados são recolhidos, nunca fatais; o validador e os testes mantêm-nos a zero.
- **`MissionRunner`** (`SimSystem`, passo 11 — "Campaign triggers"):
  - Quando o tick chega à hora certa, corre os disparos adiados.
  - A cada `EVAL_PERIOD` = 5 ticks (4 Hz), avalia os triggers ativos e, de seguida, os objetivos.
  - Termina a missão:
    - com **vitória** quando todos os objetivos principais estão concluídos (`win_on_primaries`) ou uma ação `victory` dispara;
    - com **derrota** quando um principal falha, o jogador é eliminado (`lose_on_elimination`) ou uma ação `defeat` dispara.
  - Mantém o `World` por **referência fraca**: o runner é um dos sistemas do mundo e uma referência forte nos dois sentidos fazia a partida inteira sobreviver ao fim do jogo. Encontrado como fuga no smoke; tem teste de regressão.
- **`MissionState`** — o que é gravado:
  - estado dos objetivos;
  - disparos por trigger e último tick em que cada um disparou;
  - triggers ligados/desligados por ações;
  - disparos pendentes;
  - variáveis e temporizadores;
  - diálogos vistos;
  - entradas do Códex;
  - resultado.
  `MatchSimulation.to_dict()` inclui `"mission"`, e um save só é carregado com o `MissionDef` correspondente.
- **`MissionValidator`** — verifica cada missão e campanha sem a correr:
  - todas as referências existem: áreas (dentro do mapa), etiquetas, objetivos, diálogos, personagens, notas, temporizadores, variáveis, triggers, defs, civilizações e entradas do Códex;
  - a legenda do mapa é coerente (terrenos e objetos conhecidos); os *placements* estão dentro do mapa e têm dono válido;
  - tipos de condição/ação e comparações pertencem ao catálogo;
  - há pelo menos um objetivo principal; cada objetivo pode ser decidido (condição ou ação) e cada objetivo escondido é revelado por alguma ação;
  - notas `FACT`/`LEGEND` têm fonte;
  - todas as chaves de texto estão traduzidas (quando se passa a verificação de texto).
  Objetos do mapa que não cabem são reportados pelo `MissionMapBuilder` em `problems`.
- **Dificuldade:**
  - multiplica os `spawn_units` marcados `scaled` (`spawn_scale`, por defeito 0,6 / 1,0 / 1,4);
  - define o nível das IAs `follow`.

## 4. Narrativa e apresentação (`ui/scripts/campaign/`, `ui/scripts/screens/campaign_screen.gd`)
- **Menu principal → Campanha:**
  - Lista das quatro campanhas, cada uma com civ, protagonista, datas e progresso.
  - **Mapa de campanha** (`CampaignMapView`): costa e relevo gerados de forma determinística a partir de `map_seed`/`map_land`, rótulos geográficos e marcadores de capítulo com três estados: bloqueado, disponível e concluído. Os capítulos sem missão aparecem "em preparação".
- **Briefing** (`BriefingPanel`):
  - lugar e data;
  - texto;
  - personagens, com retrato e estatuto;
  - notas históricas, com o selo do estatuto e as fontes;
  - escolha de dificuldade;
  - botão Iniciar.
- **Códex:** entradas desbloqueadas, cada uma com selo de estatuto e fontes, e o contador "N de M".
- **Em missão** (`MissionOverlay`):
  - painel de objetivos à direita, com principais primeiro, secundários marcados, temporizador e tecla **O** para mostrar ou esconder;
  - caixa de diálogo com retrato; o narrador aparece sem retrato. Diálogos com `pause` param a simulação; Espaço/Enter avança e Esc salta;
  - cartão de **evento histórico** no topo, sem tapar o diálogo;
  - notificações: novo objetivo, objetivo concluído ou falhado, entrada do Códex.
- **Resultado** (`MissionResultPanel` no ecrã de fim):
  - vitória ou derrota com o motivo;
  - estatísticas da partida;
  - objetivos secundários cumpridos;
  - entradas do Códex desbloqueadas;
  - epílogo (só na vitória);
  - botões "Tentar de novo", "Missão seguinte" (quando aberta) e "Campanhas".
- **Retratos** (`CharacterPortraitArt`) e **mapas de campanha** (`CampaignMapArt`) são desenhados em código a partir dos dados: arte original, sem assets externos e determinística.
- `MissionEvents` (`scripts/app/`) traduz os eventos do runner em sinais para a UI e mantém o estado mostrado: objetivos, temporizador e último diálogo.

## 5. Progressão (`CampaignProgress`, `ProfileStore`, `CampaignService`)
- Perfil em `user://profiles/<id>/profile.json`, separado dos saves de partida:
  - versionado (`PROFILE_VERSION` = 1);
  - escrito de forma atómica (ficheiro temporário e depois `rename`);
  - com SHA-256 do conteúdo canónico. Um perfil corrompido é posto de lado (`.bad`) e o jogador recomeça, em vez de o jogo falhar.
- O perfil guarda, por missão:
  - se foi ganha;
  - a melhor dificuldade;
  - o melhor tempo;
  - o máximo de objetivos secundários;
  - o número de tentativas.
  Guarda também as entradas do Códex desbloqueadas.
- **Desbloqueios:**
  - a primeira missão de cada campanha está aberta desde o início;
  - cada missão abre quando a anterior da mesma campanha foi ganha;
  - as entradas do Códex são desbloqueadas pela vitória (`codex_unlocks`) ou pela ação `unlock_codex`.
- Rendição ou fim antes do primeiro tick contam como tentativa perdida.
- **Nenhum desbloqueio dá vantagem na Batalha Livre** (equidade).
- `--profile=<id>` usa `user://profiles/<id>` (testes, capturas).

## 6. Produção de conteúdo (ADR-063)
- As missões são escritas como **fontes GDScript legíveis** em `tools/campaigns/<civ>.gd`: mapa em ASCII, lados, objetivos, triggers e textos por chave, usando os ajudantes de `campaign_builder.gd`.
- `tools/generate_campaigns.sh` gera:
  - `data/campaigns/<civ>/{campaign,mission_<n>}.tres`;
  - a legenda partilhada;
  - `data/codex/*.tres`.
  A geração é **determinística**: ids de sub-recursos fixos, por isso uma nova geração a partir das mesmas fontes não altera ficheiros.
  O teste `test_campaign_content` compara a saída com `data/`.
- Os `.tres` continuam editáveis no inspetor do Godot; se forem editados à mão, a fonte tem de acompanhar a alteração (o teste deteta a divergência).
- Textos em `localization/campaign.csv`, com colunas `keys`, `pt_PT` e `en`. Usar só glifos da fonte pixel; o teste de cobertura de glifos falha se aparecer, por exemplo, `§` ou `«»`.
- Ferramentas de QA:
  - `--capture-campaign`: capturas de todos os ecrãs e de cada missão em curso;
  - `bench_campaign.gd`: custo do runner.

## 7. Testes
| Teste | Critério |
|---|---|
| `test_campaign_content` | 4 campanhas válidas (0 problemas no validador, nos dois idiomas); 4 capítulos por civ, com o capítulo I jogável pela própria civ; FACT, LEGEND e CREATIVE em cada missão, com fontes; Códex completo e traduzido; glifos cobertos; gerador reproduz `data/` |
| `test_conditions`, `test_mission_runner`, `test_mission_validator`, `test_scenario_commands`, `test_entity_tags` | comportamento exato de cada condição e ação, triggers (delay, repetição, enable/disable), vitória/derrota, validação, comandos de cenário |
| `test_mission_runner` (round-trip) | gravar/carregar com triggers pendentes → continuação idêntica; save de outra missão recusado |
| `test_campaign_progress`, `test_profile_store` | desbloqueios, melhores resultados, round-trip, perfil corrompido isolado |
| `tests/scenario/campaign/test_mission_<civ>[_2]` | **happy path** por missão (8) com comandos gravados (`MissionPlaythrough`): 0 problemas na preparação e vitória pelos objetivos principais; as missões II verificam também a mecânica própria (ardil, falsa retirada, emboscada) e mantêm o herói fora do combate (`army_except`) |
| `test_campaign_content` (F10) | capítulos I e II jogáveis por civ; o II fica `LOCKED` até o I ser ganho e passa a `next_mission`; 12 entradas no Códex |
| `test_campaign_ui`, `test_campaign_flow` | UI isolada; fluxo real menu → mapa → briefing → missão → resultado → perfil |
| Smoke (`_check_campaign`) | jogo real inicia a missão bizantina, objetivos visíveis, intro pausa, volta ao menu sem fugas |

## 8. Âmbito e próximos passos
- **Feito (F10) — Capítulo II, uma missão por campanha** (mesmas fontes, gerador, validador e *happy paths*; nenhuma condição ou ação nova):

  | Campanha | Missão | Ano | Mecânica central | Secundários | Unidades novas usadas |
  |---|---|---|---|---|---|
  | Bizantina | **Crisópolis** | 988 | Desembarque noturno com prazo até ao amanhecer; segunda vaga de barcos; sentinelas que dão o alarme se sobreviverem 2 min | Sentinelas; Delfinas | Toxotes, Guarda veterana (Varegues) |
  | Viking | **O Funeral de Harald** | c. 1040 | O cortejo fúnebre leva o "caixão" à porta e os guerreiros saem dele dentro da cidade; surtida dos cavaleiros e reforços tardios | Ardil; o escaldo sobrevive | Escaldo (aura) |
  | Mongol | **O Desfiladeiro de Juyong** | 1211 | Provocar a guarnição, recuar até ao vale e destruí-la em campo aberto; libertar os engenheiros khitan (catapultas) | Falsa retirada; engenheiros | Arqueiro montado, Estafeta do *yam* |
  | Chinesa | **O Monte da Cabeça de Boi** | 1130 | Os homens de negro dispersam a guarda do acampamento; emboscada na estrada do rio à coluna de despojos | Infiltração; coluna (objetivo revelado aos 90 s) | Bomba trovão |

  Os heróis (Basílio, Harald, Subutai, Yue Fei) são objetivo principal: morrer é derrota. Os testes mostraram que o cavalo do herói chega
  primeiro ao inimigo; é intencional (o jogador tem de o proteger), e os *happy paths* jogam como um jogador cuidadoso.

- **Feito (F1★h):**
  - o sistema completo;
  - 4 campanhas, cada uma com 4 capítulos;
  - **1 missão jogável por campanha** (capítulo I) — **F10: 2** (capítulos I e II);
  - 8 entradas do Códex — **F10: 12**;
  - UI completa;
  - perfil.
- **Fora de âmbito, por decisão do brief:**
  - missões dos capítulos III–IV (o II entrou na F10);
  - prólogo-tutorial;
  - voz e música;
  - nevoeiro de guerra (`reveal_area`);
  - alianças e diretivas de IA (`ai_directive`);
  - som (`play_sound/music`).
- **M5 Campanhas:** 4 campanhas × 4 missões (D-01), através das mesmas fontes, gerador, validador e happy paths.
