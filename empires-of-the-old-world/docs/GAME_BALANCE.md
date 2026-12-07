# Balanceamento — Empires of the Old World

Estado: **valores iniciais (v0)** para prototipagem — serão afinados com dados de simulação e playtests.
Fonte de verdade em jogo: ficheiros `.tres` em `data/`. Este documento é atualizado quando os dados mudam
(teste `balance` falha se divergirem — ver TESTING_STRATEGY.md §4).

Unidades: distâncias em **células**, velocidades em **células/s**, tempos em **segundos de jogo** (velocidade 1×).

## 1. Constantes globais (`data/balance/game_rules.tres`)

| Constante | Valor |
|---|---|
| Tick de simulação | 20 Hz |
| Capacidade de transporte base | 10 |
| População: Paço da Vila / Casa / Salão Comunal | +5 / +5 / +10 |
| População máxima (padrão) | 200 (`population_max`; o MVP pode baixar para 50 por regras de partida) |
| Raio de procura de fonte vizinha | 8 células (`resource_search_radius`) |
| Limite de stock por recurso | 999 999 (`stock_limit`) |
| Recursos iniciais "Normais" | 200 Comida · 200 Madeira · 150 Pedra · 100 Ouro |
| Unidades iniciais | 1 Paço da Vila + 3 Aldeões (+1 Batedor a partir do Vertical Slice); `MatchSetup` garante ouro, pedra, ≥ 8 árvores e 3 veados a ≤ 13 células |
| Rendimento de construção | `t = t_base × 3 / (n + 2)` |
| Reparação | 50% do custo proporcional; 2× mais lenta que construção |

## 2. Economia

### 2.1 Taxas de recolha (recurso/s, só tempo de trabalho)

| Fonte | Taxa | Quantidade por fonte | Máx. recolectores |
|---|---|---|---|
| Arbusto de bagas | 0,32 | 125 | 3 |
| Caça (veado → carcaça; F4, sem combate) | 0,42 | 300 | 5 |
| Fazenda | 0,30 | 250 | 1 |
| Árvore | 0,38 | 100 | 2 |
| Ouro (veio 2×2) | 0,36 | 800 | sem limite na F4 — só as células adjacentes livres (T-16) |
| Pedra (pedreira 2×1) | 0,34 | 350 | sem limite na F4 — só as células adjacentes livres (T-16) |

Implementado na F4: fazenda, árvore, ouro, pedra e caça (valores em `data/`). Arbusto de bagas fica para depois (fora do brief).
Velocidade do aldeão 1,8 células/s; veado 1,2 (não foge na F4).

### 2.2 Taxa efetiva com transporte
```
taxa_efetiva = C / (C / taxa + 2 × d / v_aldeão)
```
Exemplo (madeira, C = 10, d = 3 células, v = 1,8): 10 / (26,3 + 3,3) ≈ **0,34 /s ≈ 20 madeira/min por aldeão**.
A 8 células: ≈ 0,27/s (−21%) — a distância ao depósito é a principal alavanca económica (P1).

### 2.3 Referência económica (teste automático)
10 aldeões, 5 minutos, distribuição 4 comida (bagas) / 4 madeira / 2 ouro, depósitos a 3 células:
**≈ 345 comida · 410 madeira · 195 ouro** (±3%; ignora a deslocação inicial). Pendente: exige bagas.
Verificado na F4: o ciclo de 1 aldeão numa árvore a 3 células segue `C / taxa + 2·d / v` com erro ≤ 0,5% (teste de cenário, tolerância ±2%).

### 2.4 Tecnologias económicas (Era · custo · efeito)
| Tecnologia | Era | Custo | Efeito |
|---|---|---|---|
| Machados de Ferro | I | 100 C · 50 M | Madeira +15% |
| Picaretas Reforçadas | I | 100 C · 75 M | Ouro e pedra +15% |
| Arado Pesado | II | 125 C · 75 M | Fazendas +100 comida |
| Carrinhos de Mão | II | 175 C · 50 M | Capacidade +3; aldeões +10% velocidade |
| Serra de Duas Mãos | III | 300 C · 200 M | Madeira +15% |
| Rotação de Culturas | III | 250 C · 150 M | Fazendas +150 comida, +10% taxa |
| Poços Profundos | III | 200 C · 150 M | Ouro e pedra +15% |
| Guildas | III | 300 C · 200 O | Taxa do mercado 30% → 15% |

## 3. Combate

### 3.1 Fórmula (ver COMBAT.md §2)
```
dano = max(1, max(0, atk_m − arm_m) + max(0, atk_p − arm_p) + Σ bónus_classe) × modificadores
```

### 3.2 Unidades (Era · custo · tempo · HP · ataque · armadura m/p · alcance · cooldown · velocidade · pop)

| Unidade | Era | Custo | Treino | HP | Ataque | Arm. m/p | Alc. | CD | Vel. | Bónus |
|---|---|---|---|---|---|---|---|---|---|---|
| Aldeão | I | 50 C | 20 | 25 | 3 m | 0/0 | 0 | 2,0 | 1,8 | — |
| Miliciano | I | 50 C · 20 O | 18 | 45 | 5 m | 0/1 | 0 | 2,0 | 1,6 | +3 vs edifícios |
| Lanceiro | II | 35 C · 25 M | 20 | 45 | 3 m | 0/0 | 0 | 2,5 | 1,6 | +12 vs cavalaria, +3 vs arq. montado |
| Escaramuçador | II | 25 C · 35 M | 22 | 30 | 2 p | 0/3 | 4 | 3,0 | 1,6 | +3 vs arqueiros, +2 vs haste |
| Arqueiro | II | 25 M · 45 O | 25 | 30 | 4 p | 0/0 | 4 | 2,0 | 1,6 | +3 vs haste |
| Batedor | II | 80 C | 28 | 70 | 4 m | 0/2 | 0 | 2,0 | 2,6 | +4 vs arqueiros, +4 vs cerco |
| Soldado de Linha | III | 60 C · 20 O | 18 | 60 | 9 m | 1/1 | 0 | 2,0 | 1,6 | +6 vs edifícios |
| Piqueiro | III | 35 C · 25 M | 20 | 55 | 4 m | 0/0 | 0 | 2,5 | 1,6 | +20 vs cavalaria |
| Besteiro | III | 25 M · 45 O | 25 | 35 | 5 p | 0/0 | 5 | 2,0 | 1,6 | +3 vs haste |
| Cavaleiro | III | 60 C · 75 O | 30 | 120 | 10 m | 2/2 | 0 | 1,8 | 2,3 | — |
| Arqueiro Montado | III | 40 M · 70 O | 32 | 55 | 6 p | 0/0 | 4 | 2,0 | 2,4 | — |
| Aríete | III | 160 M · 75 O | 36 | 175 | 2 m | 0/150 | 0 | 5,0 | 0,9 | +125 vs edifícios |
| Catapulta | III | 120 M · 135 O | 40 | 60 | 35 m (área 1,0) | 0/6 | 7 | 6,0 | 0,9 | +40 vs edifícios |
| Guarda Veterano | IV | 60 C · 20 O | 18 | 70 | 12 m | 2/2 | 0 | 2,0 | 1,6 | +8 vs edifícios |
| Trabuco | IV | 200 M · 200 O | 50 | 150 | 200 m | 2/8 | 12 (mín. 3) | 10,0 | 0,8 | +250 vs edifícios |

### 3.3 Unidades únicas (valores provisórios — afinados no M4)
| Unidade | Civ. | Custo | HP | Ataque | Arm. m/p | Vel. | Particularidade |
|---|---|---|---|---|---|---|---|
| Skutatos | Bizantina | 55 C · 40 O | 70 | 8 m | 1/5 | 1,4 | Resiste a arqueiros |
| Ulfhednar | Viking | 60 C · 30 O | 60 | 10 m | 0/1 | 1,9 | +25% ataque < 50% HP |
| Cavaleiro das Estepes | Mongol | 60 M · 60 O | 60 | 7 p | 0/1 | 2,7 | Alcance 4 |
| Alabardeiro Ji | Chinesa | 45 C · 30 M · 15 O | 60 | 7 m | 1/0 | 1,5 | Alcance 1,5; +18 vs cavalaria |

## 4. Matriz de counters (intenção de design)
Valores = vantagem esperada em combate de **custo igual** (✔✔ forte · ✔ ligeira · ≈ neutra · ✖ desvantagem).

| Atacante ↓ / Alvo → | Choque | Haste | Arqueiro | Escaram. | Cav. lig. | Cav. pes. | Arq. mont. | Cerco |
|---|---|---|---|---|---|---|---|---|
| Choque | ≈ | ✔ | ✔ | ✔✔ | ✖ | ✖ | ✖ | ✔✔ |
| Haste | ✖ | ≈ | ✖ | ✔ | ✔✔ | ✔✔ | ✔ | ✔ |
| Arqueiro | ✔ | ✔✔ | ≈ | ✖ | ✖ | ✖ | ≈ | ✖ |
| Escaramuçador | ✖ | ✔ | ✔✔ | ≈ | ✖ | ✖ | ✔✔ | ✖ |
| Cavalaria ligeira | ✖ | ✖ | ✔✔ | ✔✔ | ≈ | ✖ | ✔ | ✔✔ |
| Cavalaria pesada | ✔ | ✖ | ✔✔ | ✔✔ | ✔ | ≈ | ✔ | ✔✔ |

### 4.1 Verificações de tempo-para-matar (1v1, sem tecnologias)
| Duelo | Dano/golpe | Golpes | Tempo | Vencedor |
|---|---|---|---|---|
| Lanceiro → Batedor | 3+12−0 = 15 | 5 | 12,5 s | **Lanceiro** (Batedor precisa de 12 golpes = 24 s) |
| Batedor → Arqueiro | 4+4 = 8 | 4 | 8 s | **Batedor** (Arqueiro: 4−2 = 2 → 35 golpes) |
| Arqueiro → Lanceiro | 4+3 = 7 | 7 | 14 s | **Arqueiro** (com distância) |
| Escaramuçador → Arqueiro | 2+3 = 5 | 6 | 18 s | **Escaramuçador** (Arqueiro: 4−3 = 1 → 30 golpes) |
| Miliciano → Lanceiro | 5 | 9 | 18 s | **Miliciano** (Lanceiro: 3 → 15 golpes = 37,5 s) |

### 4.2 Regra de eficiência de custo
Um counter "✔✔" deve vencer um combate de custo igual (≥ 600 recursos de cada lado) mantendo **≥ 40% do exército**.
Verificado por teste automático com os dados reais (COMBAT.md §10).

## 5. Edifícios

| Edifício | Era | Custo | Tempo | HP | Arm. m/p | Footprint | Pop | Notas |
|---|---|---|---|---|---|---|---|---|
| Paço da Vila (`building.town_center`) | I (+III) | 275 M · 100 P | 150 | 2400 | 3/5 | 4×4 | +5 | Depósito de tudo. Alcance 6, 1 flecha +1/aldeão guarnecido (com combate) |
| Casa | I | 30 M | 25 | 550 | 0/5 | 2×2 | +5 | |
| Moinho / Serração / Entreposto mineiro | I | 100 M | 35 | 800 | 0/5 | 2×2 | — | Depósitos: comida / madeira / ouro e pedra |
| Campo de cultivo (fazenda) | I | 60 M | 15 | 400 | 0/0 | 3×3 | — | 250 comida, 1 agricultor, não bloqueia |

Implementados na F4: Paço da Vila, Casa, Moinho, Serração, Entreposto mineiro e Campo de cultivo (`data/buildings/`). Cancelar devolve
`floor(custo × (1 − progresso))`; HP em construção = `max_hp × (0,1 + 0,9 × progresso)`.
| Quartel | I | 175 M | 50 | 1200 | 0/5 | 3×3 | — | |
| Paliçada (segmento) | I | 2 M | 6 | 250 | 2/5 | 1×1 | — | |
| Campo de Tiro / Estábulo | II | 175 M | 50 | 1200 | 0/5 | 3×3 | — | |
| Ferraria | II | 150 M | 40 | 1100 | 0/5 | 3×3 | — | |
| Mercado | II | 175 M | 60 | 1300 | 0/5 | 4×4 | — | |
| Torre de Vigia | II | 25 M · 125 P | 80 | 1000 | 1/7 | 1×1 | — | Alcance 7, ataque 5 p |
| Muralha de pedra (segmento) | II | 5 P | 8 | 1500 | 8/10 | 1×1 | — | |
| Portão | II | 30 P | 70 | 2750 | 6/6 | 4×1 | — | |
| Universidade | III | 200 M | 60 | 2100 | 2/8 | 3×3 | — | |
| Oficina de Cerco | III | 200 M | 50 | 1500 | 0/5 | 4×4 | — | |
| Castelo | III | 650 P | 200 | 4800 | 8/11 | 4×4 | +20 | Alcance 8, 4 flechas +1/unidade guarnecida |
| Maravilha | IV | 1000 de cada | 2400 | 4800 | 0/0 | 5×5 | — | Vitória por Maravilha |

## 6. Eras

| Transição | Custo | Tempo | Requisito |
|---|---|---|---|
| Fundação → Expansão | 450 C · 50 O | 60 | 2 edifícios distintos da Era I (exc. Casa) |
| Expansão → Império | 750 C · 250 O | 110 | 2 edifícios distintos da Era II |
| Império → Hegemonia | 1000 C · 700 O · 150 P | 150 | 2 edifícios distintos da Era III |

Tempos-alvo (jogador competente / IA Normal): Era II aos 9–12 min · Era III aos 17–22 min · Era IV aos 28–34 min.

## 7. Tecnologias militares (seleção)
| Tecnologia | Era | Custo | Efeito |
|---|---|---|---|
| Forja | II | 150 C | +1 ataque corpo-a-corpo (infantaria e cavalaria) |
| Flechas Temperadas | II | 100 C · 50 O | +1 ataque e +1 alcance (arqueiros) |
| Cota de Malha | II | 100 C | Infantaria +1/+1 |
| Couraça Equestre | II | 150 C | Cavalaria +1/+1 |
| Gibão Acolchoado | II | 100 C | Arqueiros +1/+1 |
| Alvenaria | III | 175 M · 150 P | Edifícios +10% HP, +1/+1 armadura |
| Seteiras | III | 200 C · 100 O | Torres +1 alcance; sem mínimo de alcance |
(Tecnologias de nível II/III de cada linha seguem o padrão +1/+1 com custo ×1,8 — tabela completa no M3.)

## 8. KPIs e processo de balanceamento

| KPI | Alvo | Fonte |
|---|---|---|
| Taxa de vitória por civilização (IA Difícil vs IA Difícil, ≥ 200 partidas por par) | 45–55% | Soak de balanceamento |
| Duração média de partida 1v1 (IA Normal vs jogador médio) | 20–40 min | Playtests + estatísticas |
| Tempo até Era II (IA Normal) | 9–13 min | Soak |
| Eficiência de counters (§4.2) | ≥ 40% sobreviventes | Teste automático |
| % de unidades nunca produzidas (por civ., nas simulações) | < 15% | Soak |
| Tempo de aldeões inativos (IA Normal) | < 5% | Estatísticas |

Processo (ciclo por milestone):
1. Exportar dados (`scripts/tools/export_balance.gd` → CSV) e estatísticas de partidas (`export_match_stats.gd`).
2. Analisar em folha de cálculo (curvas de custo-eficiência, *payback* de tecnologias económicas, taxas de vitória).
3. Propor alterações numa tabela "antes/depois/justificação" neste documento.
4. Aplicar nos `.tres`, correr testes `balance` e soak, registar em DEVELOPMENT_LOG.md.

**Payback de tecnologias económicas** (exemplo — Machados de Ferro com 8 lenhadores):
ganho ≈ 8 × 20/min × 15% = 24 madeira/min → custo 150 recuperado em ≈ **6,3 min** (alvo: payback ≤ 8 min para tecnologias da Era I).
