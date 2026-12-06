# Plano de Campanha

Estado: proposta · Módulo: `scripts/campaign/` · Dados: `data/campaigns/` · Conteúdo histórico: HISTORICAL_REFERENCE.md §6

## 1. Objetivos
- Missões construídas **com dados** (editáveis sem programar), reutilizando todos os sistemas de jogo.
- Narrativa clara, curta e com personagens memoráveis; objetivos sempre visíveis.
- Progressão persistente por perfil; gravação a meio da missão com estado dos triggers.

## 2. Modelo de dados
| Def | Conteúdo |
|---|---|
| `CampaignDef` | `id`, civilização, título, ilustração, lista ordenada de `MissionDef`, regras de desbloqueio |
| `MissionDef` | mapa (`.tres` desenhado à mão), jogadores (civ, cor, IA, equipas, recursos, era), entidades iniciais, `objectives`, `triggers`, `dialogues`, intro/epílogo, música, dificuldade permitida, recompensas |
| `ObjectiveDef` | `id`, tipo (principal/secundário), texto, condição de conclusão, condição de falha, visível desde o início? |
| `TriggerDef` | `id`, `conditions: Array[ConditionDef]` (E/OU), `actions: Array[ActionDef]`, `repeatable`, `delay` |
| `DialogueDef` | sequência de falas (`CharacterDef`, texto-chave, retrato/emoção, pausa do jogo?) |
| `CharacterDef` | nome, retrato(s), `UnitDef` do herói (se jogável), regra de morte (derrota/retirada) |

### 2.1 Catálogo de condições (fechado, extensível com revisão)
`time_elapsed` · `entity_in_area` · `entity_destroyed` · `entities_of_type_count` · `resource_amount` · `building_completed` · `tech_researched` · `age_reached` · `objective_state` · `variable_compare` · `player_eliminated` · `hero_hp_below`

### 2.2 Catálogo de ações
`show_dialogue` · `set_objective_state` · `add_objective` · `spawn_units` · `give_resources` · `change_owner` · `reveal_area` · `move_camera` · `ai_directive` (ver AI.md §7) · `set_variable` · `play_sound/music` · `victory` · `defeat` · `enable_tech/unit` · `start_timer`

### 2.3 Escape hatch
Missões excecionais podem anexar um `MissionScript` (GDScript) que só usa a API de condições/ações + comandos.
Regra: se ≥ 2 missões precisarem da mesma lógica num script, ela passa a condição/ação do catálogo.

## 3. Execução (`MissionRunner`)
- Carrega `MissionDef` → configura a partida (mapa, jogadores, entidades) → regista triggers.
- Avalia triggers no passo 11 do tick (TECHNICAL_ARCHITECTURE §7.3), a 4 Hz, só os ativos; condições indexadas por tipo de evento quando possível (ex.: `entity_destroyed` só reavalia em `EntityDied`).
- Estado gravável: triggers disparados, timers, variáveis, estado dos objetivos, diálogos vistos.

## 4. Narrativa e apresentação
- Intro: ilustração pixel art estática + texto narrado (legendado; voz é D-09).
- Em missão: caixas de diálogo com retrato; opção de pausar o jogo durante diálogos importantes.
- Painel de objetivos à direita; notificações quando mudam.
- Epílogo: texto + estatísticas + objetivos secundários cumpridos + entradas do Códex desbloqueadas.
- Ecrã de campanha: mapa ilustrado da região com os pontos de missão.

## 5. Progressão
- Perfil (`user://profiles/<id>/profile.json`): missões concluídas, melhor resultado por dificuldade, objetivos secundários, Códex, desbloqueios para Batalha Livre.
- Desbloqueios: missão seguinte; campanhas de outras civilizações abertas desde o início (escolha do jogador) após o prólogo.
- Sem progressão que dê vantagem numérica em Batalha Livre (equidade).

## 6. Ferramentas de produção
- Edição de missões no editor do Godot (inspetor de Resources) + cena de debug para áreas/triggers.
- Validador: todas as referências (áreas, IDs de entidades, personagens, chaves de texto) resolvem; objetivos principais têm condição de conclusão alcançável.
- "Saltar para trigger" e "completar objetivo" em builds de debug para QA.

## 7. Testes
| Teste | Critério |
|---|---|
| Validação de dados de todas as missões | 0 referências partidas |
| Unitários de condições/ações | Comportamento exato |
| Gravar/carregar a meio de missão com triggers pendentes | Estado idêntico após *round-trip* |
| Cenário automatizado por missão ("happy path" com comandos gravados) | Missão concluível; 0 erros na consola |
| Revisão narrativa e factual | Checklist em HISTORICAL_REFERENCE.md §8 |

## 8. Âmbito por milestone
- **M3 Vertical Slice:** sistema completo + 1 missão de demonstração.
- **M4 Alpha:** prólogo-tutorial (3 missões).
- **M5 Campanhas:** 4 campanhas × 4 missões (D-01).
