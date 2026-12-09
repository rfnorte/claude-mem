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
| Fila de produção por edifício (F5) | 5 (`production_queue_max`); custo pago ao enfileirar, cancelar devolve 100% |
| Trela de combate automático (F5) | 8 células (`combat_leash`) |
| Aquisição de alvos (F5) | 5 Hz; responde ao último atacante a ≤ visão + 4; alvo automático "fugiu" a > visão + 2 |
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

### 2.4 Tecnologias económicas (Era · custo · efeito) — **implementadas na F6**
| Tecnologia | Era | Custo | Tempo | Onde | Efeito |
|---|---|---|---|---|---|
| Machados de ferro | I | 100 C · 50 M | 25 s | Serração | Madeira +15% (`gather_bonus[wood]` ×1,15) |
| Picaretas reforçadas | I | 100 C · 75 M | 30 s | Entreposto mineiro | Ouro e pedra +15% |
| Charrua | II | 125 C · 75 M | 30 s | Moinho | Campos +100 comida |
| Cangas de carga | II | 175 C · 50 M | 40 s | Paço da Vila | Capacidade +3; aldeões +10% velocidade |
| Serra braçal | III | 300 C · 200 M | 50 s | Serração (requer Machados) | Madeira +15% (acumula: ×1,3225) |
| Afolhamento trienal | III | 250 C · 150 M | 60 s | Moinho (requer Charrua) | Campos +150 comida, taxa ×1,1 |
| Poços profundos | III | 200 C · 150 M | 50 s | Entreposto (requer Picaretas) | Ouro e pedra +15% |
| Guildas | III | 300 C · 200 O | — | Mercado | Taxa do mercado 30% → 15% (**não implementada**: sem Mercado) |

Nomes F6 face à tabela anterior (originalidade, `ip-originality.md`): Serra de Duas Mãos → **Serra braçal**, Arado Pesado → **Charrua**,
Rotação de Culturas → **Afolhamento trienal**, Carrinhos de Mão → **Cangas de carga**. Os multiplicadores do mesmo stat multiplicam-se
(ADR-040): Bizantinos com Picaretas e Poços recolhem ouro ×1,1 × 1,15 × 1,15 ≈ ×1,455.

## 3. Combate

### 3.1 Fórmula (ver COMBAT.md §2)
```
dano = max(1, max(0, atk_m − arm_m) + max(0, atk_p − arm_p) + Σ bónus_classe) × modificadores
```

### 3.2 Unidades (Era · custo · tempo · HP · ataque · armadura m/p · alcance · cooldown · velocidade · pop)

| Unidade | Era | Custo | Treino | HP | Ataque | Arm. m/p | Alc. | CD | Vel. | Bónus |
|---|---|---|---|---|---|---|---|---|---|---|
| Aldeão | I | 50 C | 20 | 25 | 3 m | 0/0 | 0 | 2,0 | 1,8 | — |
| Peão (`unit.militia`) | I | 50 C · 20 O | 18 | 45 | 5 m | 0/1 | 0 | 2,0 | 1,6 | +3 vs edifícios, **+4 vs cerco** (F5) |
| Lanceiro | II | 35 C · 25 M | 20 | 45 | 3 m | 0/0 | 0 | 2,5 | 1,6 | **+15** vs cavalaria (F5; era +12), +3 vs arq. montado |
| Dardeiro (`unit.skirmisher`) | II | 25 C · 35 M | 22 | 30 | 2 p | 0/3 | 4 | 3,0 | 1,6 | +3 vs arqueiros, +2 vs haste |
| Arqueiro | II | 25 M · 45 O | 25 | 30 | 4 p | 0/0 | 4 | 2,0 | 1,6 | +3 vs haste |
| Batedor | II | 80 C | 28 | 70 | 4 m | 0/2 | 0 | 2,0 | 2,6 | +4 vs arqueiros, +4 vs cerco |
| Soldado de Linha | III | 60 C · 20 O | 18 | 60 | 9 m | 1/1 | 0 | 2,0 | 1,6 | +6 vs edifícios |
| Piqueiro | III | 35 C · 25 M | 20 | 55 | 4 m | 0/0 | 0 | 2,5 | 1,6 | +20 vs cavalaria |
| Besteiro | III | 25 M · 45 O | 25 | 35 | 5 p | 0/0 | 5 | 2,0 | 1,6 | +3 vs haste |
| Cavaleiro | III | 60 C · 75 O | 30 | 120 | 10 m | 2/2 | 0 | 1,8 | 2,3 | — |
| Arqueiro Montado | III | 40 M · 70 O | 32 | 55 | 6 p | 0/0 | 4 | 2,0 | 2,4 | — |
| Aríete | III | 160 M · 75 O | 36 | 175 | 2 m | 0/150 | 0 | 5,0 | 0,9 | +125 vs edifícios |
| Catapulta | III | 120 M · 135 O | 40 | 60 | 35 m (área 1,0) | 0/6 | 7 (**mín. 2**, F5) | 6,0 | 0,9 | +40 vs edifícios |
| Guarda Veterano | IV | 60 C · 20 O | 18 | 70 | 12 m | 2/2 | 0 | 2,0 | 1,6 | +8 vs edifícios |
| Trabuco | IV | 200 M · 200 O | 50 | 150 | 200 m | 2/8 | 12 (mín. 3) | 10,0 | 0,8 | +250 vs edifícios |

**Implementados na F5** (`data/units/`, todas com população 1 e `auto_attack`): Peão, Lanceiro, Arqueiro, Dardeiro, Batedor, Cavaleiro,
Aríete e Catapulta, com os valores da tabela (as eras ainda não restringem o treino). Valores novos da F5:

| Unidade | Windup (s) | Visão | Projétil (células/s) | Notas |
|---|---|---|---|---|
| Peão / Lanceiro | 0,4 | 6 | — | |
| Arqueiro / Dardeiro | 0,5 | 7 | 7 | Projétil persegue o alvo (ADR-030) |
| Batedor / Cavaleiro | 0,3 | 8 / 6 | — | |
| Aríete | 1,0 | 4 | — | Só ataca edifícios (`attacks_units = false`) |
| Catapulta | 1,0 | 8 | 4 | Área 1,0 com queda 100% → 50% para a borda; fogo amigo |
| Aldeão | — | — | — | Ataca por ordem (3 m, CD 2,0), não adquire alvos sozinho |

**F6 — eras e melhorias de linha.** As eras passam a restringir o treino (Peão: I; Lanceiro, Arqueiro, Dardeiro, Batedor: II;
Cavaleiro, Aríete, Catapulta: III). As melhorias são tecnologias `UPGRADE_UNIT` investigadas no edifício da linha; a unidade nova custa o
mesmo que a de base e as vivas são convertidas mantendo o dano sofrido:

| Melhoria (tecnologia) | Era | Custo da tecnologia | Unidade resultante | HP | Ataque | Arm. m/p | Alc. | Vel. | Bónus |
|---|---|---|---|---|---|---|---|---|---|
| Sargentos (Quartel) | III | 200 C · 100 O | Sargento (`line_soldier`) | 60 | 9 m | 1/1 | 0 | 1,6 | +6 edifícios, +4 cerco |
| Guarda veterana (Quartel, req. Sargentos) | IV | 350 C · 250 O | Guarda veterano | 70 | 12 m | 2/2 | 0 | 1,6 | +8 edifícios, +4 cerco |
| Piqueiros (Quartel) | III | 215 C · 90 O | Piqueiro | 55 | 4 m | 0/0 | 0 | 1,6 | +20 cavalaria, +4 arq. montado |
| Besteiros (Campo de tiro) | III | 125 C · 75 O | Besteiro | 35 | 5 p | 0/0 | 5 | 1,6 | +3 haste |
| Besteiros pesados (req. Besteiros) | IV | 350 C · 300 O | Besteiro pesado | 40 | 6 p | 0/0 | 5 | 1,6 | +3 haste |
| Dardeiros veteranos (Campo de tiro) | III | 200 M | Dardeiro veterano | 35 | 3 p | 0/4 | 5 | 1,6 | +4 arqueiros, +3 haste |
| Ginetes (Estábulo) | III | 150 C · 50 O | Ginete | 85 | 6 m | 0/2 | 0 | 2,7 | +6 arqueiros, +6 cerco |
| Cavaleiros couraçados (Estábulo) | IV | 300 C · 300 O | Cavaleiro couraçado | 140 | 12 m | 2/3 | 0 | 2,3 | — |
| Aríetes reforçados (Oficina) | IV | 300 C | Aríete reforçado | 200 | 3 m | 0/180 | 0 | 0,9 | +150 edifícios |
| Onagros (Oficina) | IV | 800 C · 500 O | Onagro | 70 | 45 m (área 1,25) | 0/6 | 8 (mín. 2) | 0,9 | +50 edifícios |

Mudanças face à proposta, todas medidas no teste de counters com dados reais:
- **Lanceiro +15 vs cavalaria** (era +12): com +12 a vantagem contra o Cavaleiro dependia do lado do mapa (0/10 sobreviventes num dos lados);
  com +15 passa nos dois lados (8/10 e 5/10 sobreviventes, ≥ 40%).
- **Peão +4 vs cerco**: sem ele o Peão contra Catapulta ficava em 3/9 (choque → cerco é ✔✔ na matriz).
- **Catapulta com alcance mínimo 2**: sem ele atingia-se a si própria (fogo amigo) a curta distância.

### 3.3 Unidades exclusivas (**implementadas na F6**; valores provisórios — afinados no M4)
| Unidade | Civ. | Era · onde | Custo | Treino | HP | Ataque | Arm. m/p | Alc. | Vel. | Particularidade |
|---|---|---|---|---|---|---|---|---|---|---|
| Escutato (`skutatos`) | Bizantina | III · Quartel | 55 C · 40 O | 20 s | 70 | 8 m | 1/5 | 0 | 1,4 | Resiste a arqueiros; +3 edifícios |
| Ulfhednar | Viking | III · Quartel | 60 C · 30 O | 16 s | 60 | 10 m | 0/1 | 0 | 1,9 | Fúria: ataque ×1,25 abaixo de 50% HP |
| Cavaleiro da estepe | Mongol | III · Campo de tiro | 60 M · 60 O | 30 s | 60 | 7 p | 0/1 | 4 | 2,7 | Arqueiro montado (tags `cavalry`, `ranged`) |
| Alabardeiro ji | Chinesa | III · Quartel | 45 C · 30 M · 15 O | 20 s | 60 | 7 m | 1/0 | 0 | 1,5 | +18 cavalaria, +4 arq. montado (alcance 1,5 adiado — CIVILIZATIONS §8) |

### 3.4 Arqueiro montado e unidades especiais (**F10**; valores provisórios — afinados no M4)
| Unidade | Civ. | Era · onde | Custo | Treino | HP | Ataque | Arm. m/p | Alc. | Vel. | Particularidade |
|---|---|---|---|---|---|---|---|---|---|---|
| Arqueiro montado (`horse_archer`) | Todas exceto Chinesa | III · Campo de tiro | 40 M · 70 O | 34 s | 50 | 5 p | 0/1 | 4 | 2,5 | Linha comum; tags `cavalry`, `ranged`, `mounted_archer` |
| Arqueiro montado veterano | idem | IV · (melhoria) | 40 M · 70 O | 34 s | 60 | 6 p | 1/1 | 4 | 2,5 | Tecnologia "Arqueiro montado veterano": 250 C · 200 O, 50 s, Era IV, Campo de tiro |
| Toxotes | Bizantina | III · Campo de tiro | 30 M · 45 O | 27 s | 35 | 5 p | 0/1 | 5 | 1,6 | +2 vs infantaria; **+1 alcance** a ≤ 4 células de uma fortificação própria |
| Escaldo (`skald`) | Viking | II · Quartel / Salão do Jarl | 60 C · 40 O | 24 s | 55 | — | 1/1 | — | 1,8 | Não ataca; **aura**: infantaria aliada a ≤ 4 células +1 ataque corpo a corpo |
| Estafeta do *yam* (`yam_courier`) | Mongol | II · Estábulo / Ordu | 70 C · 20 O | 26 s | 55 | 3 m | 0/2 | 0 | 2,8 | Visão 11; **aura**: aliados a ≤ 4 células +10% velocidade |
| Bomba trovão (`thunderclap_bomb`) | Chinesa | III · Oficina de cerco / Academia Hanlin | 110 M · 120 O | 40 s | 55 | 24 m | 0/5 | 6 (mín. 2) | 0,9 | Área 1,75; +18 edifícios, +6 infantaria; tags `siege`, `gunpowder` |

Regras das auras (ADR-068): recalculadas a cada 4 ticks; de várias fontes aplica-se a **maior**, nunca a soma; o reforço de ataque só se soma
a unidades com ataque corpo a corpo. A lacuna chinesa passou de "Dardeiro veterano" para "Arqueiro montado veterano" (a linha comum agora existe,
como o GDD pedia).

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
| Lanceiro → Batedor | 3+15−0 = 18 | 4 | 10 s | **Lanceiro** (Batedor precisa de 12 golpes = 24 s) |
| Batedor → Arqueiro | 4+4 = 8 | 4 | 8 s | **Batedor** (Arqueiro: 4−2 = 2 → 35 golpes) |
| Arqueiro → Lanceiro | 4+3 = 7 | 7 | 14 s | **Arqueiro** (com distância) |
| Escaramuçador → Arqueiro | 2+3 = 5 | 6 | 18 s | **Escaramuçador** (Arqueiro: 4−3 = 1 → 30 golpes) |
| Peão → Lanceiro | 5 | 9 | 18 s | **Peão** (Lanceiro: 3 → 15 golpes = 37,5 s) |

Na F5 estes cinco duelos são verificados por teste com os dados reais (`test_counters.gd`): nº de golpes exato e vencedor.

### 4.2 Regra de eficiência de custo
Um counter "✔✔" deve vencer um combate de custo igual (≥ 600 recursos de cada lado) mantendo **≥ 40% do exército**.
Verificado por teste automático com os dados reais (COMBAT.md §12): **F5 — 9 pares ✔✔ verificados nos dois lados do mapa**
(Choque→Escaram./Cerco, Haste→Cav. lig./Cav. pes., Arqueiro→Haste, Escaram.→Arqueiro, Cav. lig.→Arqueiro/Cerco, Cav. pes.→Arqueiro),
cada um com ≥ 40% sobrevivente; espelhos corpo-a-corpo sem lado decisivo (≤ 50% de diferença).

## 5. Edifícios

| Edifício | Era | Custo | Tempo | HP | Arm. m/p | Footprint | Pop | Notas |
|---|---|---|---|---|---|---|---|---|
| Paço da Vila (`building.town_center`) | I (+III) | 275 M · 100 P | 150 | 2400 | 3/5 | 4×4 | +5 | Depósito de tudo. Alcance 6, 1 flecha +1/aldeão guarnecido (com combate) |
| Casa | I | 30 M | 25 | 550 | 0/5 | 2×2 | +5 | |
| Moinho / Serração / Entreposto mineiro | I | 100 M | 35 | 800 | 0/5 | 2×2 | — | Depósitos: comida / madeira / ouro e pedra |
| Campo de cultivo (fazenda) | I | 60 M | 15 | 400 | 0/0 | 3×3 | — | 250 comida, 1 agricultor, não bloqueia |

Implementados na F4: Paço da Vila, Casa, Moinho, Serração, Entreposto mineiro e Campo de cultivo (`data/buildings/`). Cancelar devolve
`floor(custo × (1 − progresso))`; HP em construção = `max_hp × (0,1 + 0,9 × progresso)`.
**F5:** Quartel, Campo de tiro, Estábulo e Oficina de cerco implementados (sem restrição de era ainda); o Paço da Vila treina Aldeões (50 C, 20 s)
e tem armadura 3/5; os restantes edifícios 0/5. HP atual = HP construído − dano (ADR-036).
| Quartel | I | 175 M | 50 | 1200 | 0/5 | 3×3 | — | Treina Peão, Lanceiro (F5) |
| Paliçada (segmento) | I | 2 M | 6 | 250 | 2/5 | 1×1 | — | |
| Campo de Tiro / Estábulo | II | 175 M | 50 | 1200 | 0/5 | 3×3 | — | Treinam Arqueiro, Dardeiro / Batedor, Cavaleiro (F5) |
| Mercado | II | 175 M | 60 | 1300 | 0/5 | 4×4 | — | |
| Torre de Vigia | II | 25 M · 125 P | 80 | 1000 | 1/7 | 1×1 | — | Alcance 7, ataque 5 p |
| Muralha de pedra (segmento) | II | 5 P | 8 | 1500 | 8/10 | 1×1 | — | |
| Portão | II | 30 P | 70 | 2750 | 6/6 | 4×1 | — | |
| Universidade | III | 200 M | 60 | 2100 | 2/8 | 3×3 | — | |
| Oficina de Cerco | III | 200 M | 50 | 1500 | 0/5 | 4×4 | — | Treina Aríete, Catapulta (F5) |
| Forja (`building.blacksmith`, F6) | II | 150 M | 40 | 1100 | 0/5 | 3×3 | — | Tecnologias de ataque e armadura (§7) |
| Hipódromo (Bizantinos, F6) | II | 200 M · 50 P | 60 | 1500 | 0/5 | 3×3 | — | Estábulo com `work_rate` 1,2 (Cavaleiro 30 → 25 s) |
| Salão do Jarl (Vikings, F6) | II | 200 M | 60 | 1600 | 0/5 | 3×3 | +10 | Treina Peões; Juramento de sangue, Expedições |
| Ordu (Mongóis, F6) | II | 100 M | 30 | 900 | 0/5 | 3×3 | — | Treina Batedores; depósito de comida |
| Academia Hanlin (Chineses, F6) | II | 200 M · 50 O | 60 | 1400 | 0/5 | 3×3 | — | Forja com `work_rate` 1,15 + tecnologias exclusivas |
| Castelo | III | 650 P | 200 | 4800 | 8/11 | 4×4 | +20 | Alcance 8, 4 flechas +1/unidade guarnecida |
| Maravilha | IV | 1000 de cada | 2400 | 4800 | 0/0 | 5×5 | — | Vitória por Maravilha |

## 6. Eras

| Transição | Custo | Tempo | Requisito |
|---|---|---|---|
| Fundação → Expansão | 450 C · 50 O | 60 | 2 edifícios distintos da Era I (exc. Casa) |
| Expansão → Império | 750 C · 250 O | 110 | 2 edifícios distintos da Era II |
| Império → Hegemonia | 1000 C · 700 O · 150 P | 150 | ~~2~~ **1** edifício da Era III (F6, ADR-042) |

**Implementado na F6** (`data/ages/`, ver CIVILIZATIONS §3.1): contam os tipos distintos de edifícios **concluídos** da era atual com
`counts_for_age` (Casa, Campo e Paço da Vila não contam). Bizantinos pagam −15% ouro nas tecnologias, **exceto** eras (Hiperpiro).

Tempos-alvo (jogador competente / IA Normal): Era II aos 9–12 min · Era III aos 17–22 min · Era IV aos 28–34 min.

## 7. Tecnologias militares — **implementadas na F6** (Forja; Academia Hanlin para os Chineses)
| Tecnologia | Era | Custo | Tempo | Requer | Efeito |
|---|---|---|---|---|---|
| Aço de cadinho | II | 150 C | 40 s | — | +1 ataque corpo a corpo (infantaria e cavalaria, exceto à distância) |
| Foles hidráulicos | III | 270 C · 75 O | 60 s | Aço de cadinho | +1 ataque corpo a corpo |
| Pontas temperadas | II | 100 C · 50 O | 30 s | — | À distância +1 ataque e +1 alcance |
| Pontas perfurantes | III | 180 C · 90 O | 50 s | Pontas temperadas | À distância +1 ataque |
| Cota de malha | II | 100 C | 40 s | — | Infantaria +1/+1 |
| Armadura lamelar | III | 180 C · 50 O | 55 s | Cota de malha | Infantaria +1/+1 |
| Caparazão | II | 150 C | 45 s | — | Cavalaria +1/+1 |
| Barda lamelar | III | 270 C · 60 O | 60 s | Caparazão | Cavalaria +1/+1 |
| Gibão acolchoado | II | 100 C | 40 s | — | À distância (exceto cavalaria) +1/+1 |
| Brigantina | III | 180 C · 50 O | 55 s | Gibão acolchoado | À distância (exceto cavalaria) +1/+1 |

Bizantinos: estas tecnologias (tag `smithing`) custam ×0,85. Alvenaria e Seteiras ficam para quando houver Universidade e torres.

### 7.1 Tecnologias exclusivas
| Tecnologia | Civ. | Era | Custo | Tempo | Efeito |
|---|---|---|---|---|---|
| Fogo líquido | Bizantina | III | 300 C · 200 O | 50 s | Catapulta e Onagro: ataque ×1,25 |
| Hiperpiro | Bizantina | III | 250 C · 150 O | 45 s | Tecnologias (exceto eras) −15% ouro |
| Juramento de sangue | Viking | III | 300 C · 150 O | 45 s | Infantaria +15 HP |
| Expedições | Viking | III | 200 C · 100 O | 40 s | Aldeões +10% velocidade |
| Arcos compostos | Mongol | III | 250 M · 200 O | 45 s | Arqueiros montados +1 alcance |
| Engenheiros conquistados | Mongol | III | 300 C · 200 O | 45 s | Cerco −20% custo |
| Exames keju | Chinesa | III | 300 C · 150 O | 50 s | Tecnologias económicas −20% tempo |
| Fórmulas do Wujing | Chinesa | III | 400 C · 250 O | 60 s | Cerco ataque ×1,2 |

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

## 9. Civilizações e regressão de balanceamento (F6)

Bónus, exclusivos e lacunas em CIVILIZATIONS.md §2 (dados em `data/civilizations/`). Valores e verificação (`test_civilizations.gd`):

| Civ. | Bónus | Valor | Verificado |
|---|---|---|---|
| Bizantina | Ouro (aldeões) | ×1,1 | 113 → 124 ouro em 2400 ticks (cenário) |
| Bizantina | Fortificações (Paço da Vila) | HP ×1,2 | 2400 → 2880 |
| Bizantina | Tecnologias da forja | custo ×0,85 | Aço de cadinho 150 → 128 C (arredondado) |
| Viking | Madeira (aldeões) | ×1,1 | 110 → 120 madeira |
| Viking | Infantaria | velocidade ×1,1 | Peão 1,6 → 1,76 |
| Viking | Saque | 10% do custo | Casa (30 M) → 3 M |
| Mongol | Casas | madeira ×0,5 | 30 → 15 M |
| Mongol | Cavalaria | velocidade ×1,1 | Cavaleiro 2,3 → 2,53 |
| Mongol | Edifícios militares | tempo de construção ×0,75 | Quartel 50 → 37,5 s |
| Mongol | Campos | comida ×0,9 | 250 → 225 |
| Chinesa | Treino de aldeões | tempo ×0,87 | 400 → 348 ticks |
| Chinesa | Campos | comida ×1,15 | 250 → 288 |
| Chinesa | Cerco | HP ×1,15 | Catapulta 60 → 69 |

**Fotografia dourada** (`tests/fixtures/balance/balance_snapshot.json`, ADR-048): todos os números efetivos de 5 "civilizações"
(sem civ. + 4) × {base, tudo investigado} e dois cenários por civilização. Qualquer alteração de dados ou de fórmula falha o teste
`test_balance_regression.gd` com o caminho exato; uma alteração intencional regenera o ficheiro
(`godot --headless --path . -s res://tests/tools/update_balance_snapshot.gd`) e é justificada numa tabela antes/depois nesta secção.

Cenário de batalha de referência (orçamento 1200 recursos por lado, unidade exclusiva contra Cavaleiros, sem tecnologias):

| Lado A | Nº | Contra | Nº | Resultado | Sobreviventes (HP) | Ticks |
|---|---|---|---|---|---|---|
| Peão (sem civ.) | 18 | Cavaleiro | 9 | Derrota | 0 / 8 Cav. (795 HP) | 608 |
| Escutato | 13 | Cavaleiro | 9 | Derrota | 0 / 7 Cav. (660 HP) | 780 |
| Ulfhednar | 14 | Cavaleiro | 9 | Derrota | 0 / 7 Cav. (492 HP) | 599 |
| Cavaleiro da estepe | 10 | Cavaleiro | 9 | Derrota | 0 / 8 Cav. (810 HP) | 440 |
| Alabardeiro ji | 14 | Cavaleiro | 9 | **Vitória** | 9 Ji (378 HP) / 0 | 496 |

**Leitura crítica (para o M4):** o Cavaleiro sem tecnologias vence todas as unidades exclusivas de igual custo exceto o Ji (que tem
bónus anti-cavalaria — resultado esperado). O Escutato é anti-arqueiro e o Cavaleiro da estepe é de assédio, por isso perder contra
cavalaria pesada é coerente; o Ulfhednar perder com 14 contra 9 sugere que a fúria (+25% < 50% HP) pesa pouco contra 2 de armadura.
A fotografia **fixa** estes números; afinar é uma tarefa de balanceamento explícita, não um efeito colateral.


## 10. Perfis de IA (F7)
Valores completos e efeito de cada parâmetro em AI.md §6 (`data/ai_profiles/*.tres`). **Nenhum perfil tem bónus de recursos, custos ou visão.**

| Parâmetro | Fácil | Normal | Difícil |
|---|---|---|---|
| Decisão / tática (s) | 3 / 2 | 1 / 1 | 0,5 / 0,5 |
| Ações por minuto | 20 | 45 | 90 |
| Aldeões por era (I–IV) | 16 / 22 / 25 / 25 | 27 / 34 / 42 / 46 | 28 / 36 / 44 / 50 |
| Aldeões para avançar de era | 15, 22 | 23, 30, 38 | 22, 32, 40 |
| Divisão da recolha em paz (comida/madeira/ouro) | 0,55 / 0,35 / 0,10 | 0,56 / 0,32 / 0,12 | 0,56 / 0,32 / 0,12 |
| Divisão em guerra | 0,50 / 0,30 / 0,20 | 0,45 / 0,25 / 0,30 | 0,50 / 0,25 / 0,25 |
| Início militar / 1.º ataque possível (s) | 720 / 1200 | 600 / 780 | 600 / 780 |
| Ataque: tamanho mínimo / rácio de força | 6 / 2,0 | 10 / 1,4 | 12 / 1,1 |

**Aberturas (`data/build_orders/`, passo @ aldeões):**

| Perfil | Abertura |
|---|---|
| Fácil | Casa @5 · Serração @7 · 2.ª Casa @9 · Moinho @11 · 3 Campos @12 · Quartel @14 · Era II @15 |
| Normal | Casa @4 · Serração @6 · 2.ª Casa @8 · Moinho @10 · 3 Campos @11 · Mina @13 · Quartel @14 · 6 Campos @16 · Machados de ferro @17 · Era II @20 |
| Difícil | Casa @4 · Serração @5 · 2.ª Casa @7 · Moinho @8 · 3 Campos @9 · Machados de ferro @11 · 2.ª Serração @12 · Mina @13 · 7 Campos @15 · Quartel @16 · 9 Campos @18 · Era II @21 |

**Afinação na F7 (soak):** o Difícil começou com metas de aldeões mais altas (30/42/54/60) e ouro 0,33 em guerra: ficava com ~850 de ouro parado e
comida ≈ 0, e perdia contra o Fácil. Com metas mais baixas, eras mais cedo e ouro 0,25 em guerra vence ou esmaga o Fácil em 4 de 6 partidas (as 2 derrotas
vêm da posição 1 das sementes 2 e 4, vencidas com os lados trocados — T-30). Metas do Normal ainda por cumprir: T-32.

**Constantes de comportamento comuns aos três níveis (código, F7):** presa ou fonte não alcançada ignorada 120 s (`AISources.BLOCK_SECONDS`);
EXPANSION que não começa a investigar a era em 240 s passa a Preparação militar e a era fica em espera 300 s
(`AIStrategy.EXPANSION_PATIENCE_SECONDS`, `AGE_HOLD_SECONDS`). Com estas correções o Difícil vence 3 e domina 4 de 8 partidas contra o Fácil
(sementes 1–4, os dois lados; 1 derrota na semente 4 a partir da posição 1).
