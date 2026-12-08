# Inteligência Artificial

Estado: **implementada na F1★f (brief "Fase 7")** · Módulo: `scripts/ai/` (L3) · Dados: `data/ai_profiles/`, `data/build_orders/`
Relacionados: `scripts/victory/` (vitória/derrota), `scripts/app/match_start.gd`, `scripts/app/session_start.gd`, `tests/ai_soak/`.

## 1. Princípios
1. **Paridade:** a IA atua apenas através de `Command`s (`AIContext.issue`), sujeitos às mesmas validações que o jogador. Nunca escreve no `World`.
2. **Perceção justa:** tudo o que a IA sabe do inimigo passa pelo `AIKnowledge`, alimentado só pela visão das suas unidades e edifícios. Não há omnisciência nem batota em nenhum perfil (ver §6).
3. **Dados, não código:** dificuldade, estilo e abertura são `AIProfileDef` + `BuildOrderDef`. Não existe nenhum `if difficulty == …` no código.
4. **Barata:** decisões estratégicas ≤ 2 Hz (`think_interval` ≥ 0,5 s, validado), tática à parte (`tactical_interval`), ticks escalonados por jogador. Orçamento ≤ 1 ms/tick por IA (média).
5. **Observável:** cada decisão relevante regista o motivo (`[mm:ss] texto`, últimas 80 no `AIContext.decisions`); métricas por IA (`AIMetrics`) para o soak, o benchmark e o HUD.
6. **Determinística e gravável:** RNG próprio por IA, estado completo em `to_dict()`; uma partida carregada continua igual (teste de cenário).

## 2. Arquitetura

```
MatchSimulation.step()  ── por tick: ai.update() de cada IA, depois world.tick()
AIPlayer (1 por oponente)
 ├── AIContext        — o que os managers partilham: World (só leitura), perfil, census, knowledge,
 │                      orçamento de ações, recursos já prometidos, défice (shortfall), log; issue()/buy()
 ├── AIKnowledge      — perceção e memória filtradas pela visão (sectores de 8×8 células)
 ├── AICensus         — o que a IA possui, contado uma vez por decisão
 ├── AIStrategy       — máquina de estados estratégica (estática, pura: AISituation → Decision)
 ├── AIEconomy        — aldeões: treino, atribuição, fuga, reequilíbrio (+ AISources: onde recolher)
 ├── AIBuilder        — lista de desejos (casas, abertura, era, depósitos, quintas, produção, tecnologias)
 │                      ordenada pelo estado e cortada em planning_depth (+ AIBasePlanner: onde construir)
 ├── AIMilitary       — treino (AIArmyComposer), defesa, grupos de ataque, micro por perfil
 ├── AIScout          — exploração e palpite da base inimiga; caça final
 ├── AICommandBudget  — balde de fichas (ações por minuto do perfil)
 └── AIMetrics        — diagnóstico (nunca usado para decidir)
```

**Ordem de uma decisão (`AIPlayer._think`):** limpa `committed` → `knowledge.refresh` → `census.refresh` → amostra de ociosos → perdas →
`_note_threats` (só ameaças armadas) → `_decide` (estratégia) → `military.command` (em DEFENSE/ATTACK ou com ameaças) → `economy.run` →
`ctx.shortfall.clear()` → treino militar em guerra → `builder.run` → treino em paz → `economy.rebalance` → `scout.run` → métricas.
Nos ticks táticos intermédios (só em DEFENSE/ATTACK ou com ameaças) corre apenas knowledge → ameaças → `military.command`.

**Orçamento de ações:** cada `issue` gasta uma ficha (`actions_per_minute / 60` por segundo, capacidade = APM/10, mín. 3). Sem fichas o comando
é adiado (contado em `commands_skipped`); é este o principal travão de "eficiência" do Fácil.

**Recursos prometidos:** `ctx.buy` só emite se `stock − committed` paga o custo, e soma-o a `committed` — dois managers não gastam o mesmo ouro na mesma decisão.

**Défice (`shortfall`):** a compra prioritária que não se pode pagar (perfis `saves_for_priority`) ou a unidade que o exército quer em guerra regista o que falta;
a economia adaptativa (`adaptive_gathering`) pesa esses recursos na divisão de recolectores (`SHORTFALL_WEIGHT`).

## 3. Perceção (`AIKnowledge`)
| Informação | Fonte | Memória |
|---|---|---|
| Inimigos visíveis, animais caçáveis | unidades próprias (`def.sight`) e edifícios concluídos (`GameRules.building_sight` + meia pegada) | só o refresh atual |
| Ameaças | inimigos visíveis num sector marcado como "base" (raio `defend_radius` em torno dos edifícios próprios) | só o refresh atual; força = Σ√(PV × DPS) |
| Edifícios inimigos | vistos uma vez | até serem vistos destruídos |
| Força e mistura do exército inimigo | vistos | decaimento 0,98 / 0,95 por refresh |
| Sectores explorados e fontes de recursos | sector catalogado uma vez ao ser explorado; carcaças/fontes novas entram quando vistas (`_find_new_sites`) | gravados (as fontes recatalogam-se ao carregar) |
| Último inimigo visto, tick em que cada sector foi visto | para a caça final (§7) | gravados |

Custo: uma passagem pelas entidades e edifícios por refresh; observadores agrupados por sector, cada teste só vê os 3×3 sectores à volta.
O catálogo de fontes por sector substituiu a procura em todo o mapa (p99 da decisão Normal 7,6 → ~3,5 ms).

## 4. Estratégia (`AIStrategy`)
Máquina de estados com seis estados (pedido do brief), decisão pura e testada a partir de uma `AISituation`:

| Estado | Prioridades do construtor/exército | Entra quando | Sai quando |
|---|---|---|---|
| **DEVELOPMENT** (Desenvolvimento) | aldeões, casas, abertura, depósitos, tecnologias económicas | início; ameaça terminada; economia refeita | ver as outras linhas |
| **EXPANSION** (Expansão) | requisitos e investigação da era seguinte; poupa para ela | aldeões ≥ `age_up_villagers[era]` e a era não está a ser investigada | a era sobe (mesmo que perca aldeões entretanto) |
| **DEFENSE** (Defesa) | exército em casa, casa + edifício de produção se não houver, aldeões feridos fogem, aldeões combatem incursões pequenas (`villagers_defend`) | força das ameaças **armadas** ≥ 35% da força em casa | 8 s sem ameaças → estado anterior (ATTACK → MILITARY_PREP); ≥ 3 aldeões perdidos → RECOVERY |
| **MILITARY_PREP** (Preparação militar) | edifícios de produção, tecnologias militares, treino contínuo | `military_start_seconds` e (aldeões ≥ 70% do alvo **ou** exército inimigo visto mais forte) | exército pronto → ATTACK |
| **ATTACK** (Ataque) | grupos de ataque, reforços | tempo ≥ `first_attack_seconds`, exército ≥ `min_attack_size`, força ≥ inimiga × rácio (adaptado), alvo conhecido ou palpite | atacantes mortos / perdas ≥ `retreat_loss_ratio` → RECOVERY; sem alvos → MILITARY_PREP; ameaça em casa ≥ 50% do exército → DEFENSE |
| **RECOVERY** (Recuperação) | economia primeiro, reconstrução | ataque falhado, perdas pesadas | `recovery_seconds` e aldeões ≥ 80% do alvo |

**Histerese / anti-ciclos:** permanência mínima `state_min_seconds` (exceto DEFENSE, que interrompe tudo); defesa só termina após 8 s sem ameaças;
EXPANSION mantém-se até a era subir; ameaças de aldeões inimigos não contam. **Adaptação** (`adapts`): cada ataque falhado sobe o rácio de ataque em `adapt_ratio_step`.
Cada mudança é registada: `"[13:27] development -> expansion: 23 villagers: next age"`.

## 5. Economia e construção
- **Aldeões (`AIEconomy`):** treina até `villager_targets[era]` (para durante EXPANSION se a poupança da era o exigir); atribui ociosos ao recurso mais em falta face à divisão desejada
  (`gather_weights`, em guerra `war_gather_weights`, + défice); caça só animais vistos a ≤ 24 células; reequilibra (`rebalance_per_think`, cadência 10 s) movendo recolectores do recurso em excesso;
  ocupa fundações sem construtor (2 por decisão); pede quintas quando faltam ≥ 2 fontes de comida. Em DEFENSE só os feridos (< 60% PV) longe de edifícios fogem.
- **Fontes (`AISources`):** quintas próprias e fontes catalogadas pelo `AIKnowledge`; uma fonte que dois aldeões não conseguiram alcançar fica bloqueada 120 s e, à segunda vez, é esquecida.
- **Construtor (`AIBuilder`):** constrói uma lista de desejos por decisão — casas (`house_margin`), passo seguinte da `BuildOrderDef`, era seguinte e os seus requisitos, depósitos quando a caminhada é longa
  (`dropoff_distance`), quintas (≤ 2 em obra), edifícios de produção (`production_buildings`, ≤ `max_production_buildings`), tecnologias (`eco_techs`, `military_techs`) — ordena-a pelo estado e corta-a em `planning_depth`.
  `saves_for_priority`: pára no primeiro desejo que não consegue pagar e regista o défice; sem isso compra o que puder já.
- **Localização (`AIBasePlanner`):** anel mais próximo do âncora (TC, mina, floresta, moinho) com origem válida pelas `PlacementRules` do jogador e um corredor livre de 1 célula; ≤ 360 candidatos por chamada;
  um edifício sem espaço não é tentado durante 20 s.

## 6. Dificuldade (`AIProfileDef`)
A dificuldade muda **planeamento, tempo de reação, eficiência e tática**, nunca recursos: nenhum perfil tem bónus económico, visão extra ou custos diferentes.

| Parâmetro | Fácil | Normal | Difícil | Efeito |
|---|---|---|---|---|
| `think_interval` / `tactical_interval` (s) | 3 / 2 | 1 / 1 | 0,5 / 0,5 | reação |
| `actions_per_minute` | 20 | 45 | 90 | eficiência (fichas) |
| `planning_depth` / `saves_for_priority` | 1 / não | 3 / sim | 5 / sim | planeamento: quantos desejos considera; poupa para o prioritário |
| `house_margin` / `builders_per_building` | 1 / 1 | 3 / 2 | 5 / 3 | bloqueios de população; ritmo de construção |
| `villager_targets` (era I–IV) | 16/22/25/25 | 27/34/42/46 | 28/36/44/50 | economia |
| `age_up_villagers` / `max_age` | 15, 22 / III | 23, 30, 38 / IV | 22, 32, 40 / IV | expansão |
| `adaptive_gathering` / `rebalance_per_think` | não / 0 | sim / 1 | sim / 2 | eficiência da recolha |
| `dropoff_distance` (células) | 12 | 9 | 7 | depósitos mais próximos |
| Tecnologias económicas / militares | 1 / 0 | 5 / 5 | 7 / 12 | planeamento |
| `military_start` / `first_attack` (s) | 720 / 1200 | 600 / 780 | 600 / 780 | calendário |
| `uses_counters` / `standing_army_share` | não / 0,05 | sim / 0,1 | sim / 0,2 | composição; exército permanente |
| `min_attack_size` / `attack_strength_ratio` / `attack_groups` | 6 / 2,0 / 1 | 10 / 1,4 / 1 | 12 / 1,1 / 2 | ataque |
| `retreat_loss_ratio` / `focus_fire` / `pull_back_wounded` | — / não / não | 0,6 / não / não | 0,5 / sim / sim | tática e micro |
| `villagers_defend` / `villagers_flee` | não / não | sim / sim | sim / sim | defesa |
| `scout_delay` / `rescout_interval` (s) | nunca / 600 | 90 / 240 | 45 / 150 | exploração |
| `state_min_seconds` / `recovery_seconds` | 45 / 180 | 20 / 90 | 15 / 60 | histerese |
| `adapts` / `adapt_ratio_step` | não | sim / 0,2 | sim / 0,15 | adaptação |

`AIProfileDef.validate()` recusa decisões acima de 2 Hz e perfis sem orçamento, alvos ou unidades; os testes verificam a ordem Fácil ≤ Normal ≤ Difícil.

## 7. Militar
- **Treino:** em guerra (MILITARY_PREP/ATTACK/DEFENSE), quando um perfil que planeia (`planning_depth ≥ 3`) vê um exército inimigo mais forte, ou para manter `standing_army_share`.
  Cada edifício de produção mantém 2 na fila; um edifício sem nada pagável regista o défice (uma vez por decisão) e os outros continuam a treinar.
- **Composição (`AIArmyComposer`):** sem counters, roda pelas linhas preferidas; com counters, pontua cada unidade disponível contra a mistura inimiga vista (DPS por PV inimigo ÷ dano recebido por PV, por recurso), com bónus de preferência e penalização pela quota atual.
- **Defesa:** ataca a ameaça (armada primeiro; mais fraca com `focus_fire`); incursões de ≤ 3 soldados são enfrentadas por 4 aldeões cada (`villagers_defend`) quando o exército em casa não chega.
- **Ataque:** exército dividido em `attack_groups`; cada grupo combate inimigos a ≤ 9 células, ataca o edifício-alvo a ≤ 12 células, senão marcha para o edifício conhecido mais próximo (grupos extra repartem-se pelos outros) ou para o palpite.
  Alvos noutra região de navegação (`world.regions`) são ignorados — uma ordem sobre eles deixava o exército parado "a perseguir" para sempre. Feridos (< 30% PV) recuam (`pull_back_wounded`).
- **Batedor e palpite (`AIScout`):** a base inimiga esperada é a posição simétrica da própria (o que um jogador deduz do mapa); o batedor (o soldado livre mais rápido, ou um aldeão no início) explora sectores por explorar a partir daí, viagens de ≤ 75 s.
  **Caça final:** com o mapa explorado e nenhum edifício conhecido, o palpite passa para o último inimigo visto (se fora de vista) ou para o sector visto há mais tempo.

## 8. Resultados (F1★f)
**Soak oficial** (`tests/ai_soak/run_ai_matches.gd`, Normal vs Normal, 20 partidas × 25 min, mapa continental 96², sementes 1–20, 40 IAs).
Tabela completa no DEVELOPMENT_LOG da F1★f. Comparação com as metas:

| Métrica | Meta | Resultado | Estado |
|---|---|---|---|
| Erros / IAs paradas | 0 / 0 | 0 / 0 (20/20 partidas sem falha) | ✅ |
| Comandos recusados | < 2% | ≤ 0,3% por IA | ✅ |
| Era II (Normal) | 9–13 min | 40/40 IAs; 12:00–15:57, mediana 13:18; 12/40 dentro da meta | ⚠️ parcial |
| Aldeões aos 12 min (Normal) | ≥ 25 | 22–25, média 23,7; 2/40 ≥ 25, 28/40 ≥ 24 | ❌ quase |
| 1.º ataque (Normal) | < 16 min | 25/40 atacam em 25 min; 15:16–22:33, mediana 16:46; 6 antes dos 16 min | ❌ |
| CPU por IA (média) | ≤ 1 ms/tick | 0,056 ms/tick (máx. 0,066) | ✅ |
| CPU por IA (p99 da atualização) | ≤ 4 ms | mediana 3,87 ms, máx. 6,03 ms; picos > 20 ms em 14/40 IAs (reconstrução do `RegionMap`, T-29) | ⚠️ |

**Difícil vs Fácil** (50 min, sementes 1–4, cada uma com os dois lados = 8 partidas): o Difícil vence 3, domina 4 até ao limite
(Fácil com 0–12 aldeões e o Difícil com 33–87 unidades) e perde 1 (semente 4 a partir da posição 1 — desequilíbrio de posições, T-30).
Antes das correções finais (expansão bloqueada, ver §9) vencia só 2 e perdia 1, com 5 empates.

**Benchmark** (`tests/performance/bench_ai.gd`, 20 min, semente 1, o nível contra si próprio):

| Nível | ms/tick (média) | ms/atualização | p99 | máx. | Atualizações/s | Peso das 2 IAs no tick |
|---|---|---|---|---|---|---|
| Fácil | 0,012 | 0,73 | 3,52 | 4,59 | 0,33 | 4,0% |
| Normal | 0,045 | 0,75 | 3,15 | 5,29 | 1,20 | 12,8% |
| Difícil | 0,099 | 0,71 | 3,47 | 27,36 | 2,77 | 22,3% |

## 9. Limitações conhecidas
- Metas de ritmo do Normal parcialmente falhadas (tabela acima): a economia não chega aos 25 aldeões aos 12 min com a regra de não haver bónus.
- Posições iniciais não equilibradas em recursos pelo gerador (ver TECHNICAL_ARCHITECTURE T-30).
- Um aldeão encurralado numa bolsa sem saída (região isolada) não pode ser morto e impede a vitória por eliminação.
- Sem muralhas, torres, guarnição, comércio nem expansão com segundo Paço (sistemas ainda inexistentes); sem diretivas de campanha (§10).
- Para lá dos 40 min, bases grandes ficam sem espaço para quintas/casas no raio de construção (log "no room"; atenuado — o
  orçamento de candidatos do `AIBasePlanner` só conta as verificações completas, mas o raio continua limitado a 16 células, T-33).
- Partidas Difícil vs Fácil que o Difícil domina podem acabar empatadas aos 50 min: acabar com os últimos edifícios dispersos é lento.
- Salvaguardas (regressões do soak): uma presa que um caçador não alcançou fica ignorada 120 s; uma EXPANSION que não arranca a
  investigação da era em 240 s passa a MILITARY_PREP e deixa a era em espera 300 s (`AIStrategy.EXPANSION_PATIENCE_SECONDS`,
  `AGE_HOLD_SECONDS`); a lista `AIBuilder.AGE_BUILDINGS` cobre todos os requisitos de edifícios das eras (teste de dados).

## 10. IA de campanha (futuro)
Missões poderão atribuir um `AIProfileDef` próprio e **diretivas** via triggers (`defend_area`, `attack_wave`, `patrol`, `stop_economy`, `set_aggression`) que sobrepõem estados — a mesma IA, não uma segunda.

## 11. Debug
- HUD/estatísticas: `AIPlayer.describe()` (dificuldade, estado, exército, última decisão).
- Log de decisões gravado com a partida (`AIContext.decisions`); `--log` no executor de soak imprime-o.
- `AIMetrics.phase_usec`: custo por fase (knowledge, census, economy, builder, military, scout) — `bench_ai.gd`.

## 12. Testes
| Teste | Ficheiro | Critério |
|---|---|---|
| Perfis e aberturas válidos, conteúdo existente, ordem das dificuldades | `tests/unit/ai/test_ai_profiles.gd` | sem problemas de validação; Fácil ≤ Normal ≤ Difícil |
| Transições e histerese | `tests/unit/ai/test_ai_strategy.gd` | estados sintéticos → estado esperado |
| Orçamento de ações | `tests/unit/ai/test_ai_command_budget.gd` | ritmo, capacidade, round-trip |
| Perceção (nevoeiro, ameaças, memória, caça, round-trip) | `tests/unit/ai/test_ai_knowledge.gd` | só o que vê |
| Planeador de base | `tests/unit/ai/test_ai_base_planner.gd` | origens válidas, sem sobreposições |
| Vitória/derrota | `tests/unit/victory/test_victory_system.gd` | eliminação; quintas e fundações vazias não contam |
| Partidas | `tests/scenario/ai/test_ai_matches.gd` | economia aos 15 min; incursão → DEFENSE → retoma; Difícil destrói edifícios e vence o Fácil; determinismo e gravar/carregar com IA; dados sem `ai` |
| **Soak** | `tests/ai_soak/run_ai_matches.gd` | 20 × 25 min, 0 falhas, 0 paradas, recusas < 2% |
| CPU | `tests/performance/bench_ai.gd` | ≤ 1 ms/tick por IA |
