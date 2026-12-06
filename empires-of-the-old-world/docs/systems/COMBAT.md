# Plano de Combate

Estado: proposta · Módulo: `scripts/combat/` · Valores numéricos: GAME_BALANCE.md §3–4

## 1. Objetivos
- Counters claros e previsíveis (P2, P4): o jogador percebe porque ganhou ou perdeu um combate.
- Lógica totalmente independente das animações (a vista segue a simulação).
- Escalável: 200 unidades em combate simultâneo dentro do orçamento de tick.

## 2. Modelo de dano
```
dano_bruto = max(0, atk_melee − arm_melee) + max(0, atk_pierce − arm_pierce)
           + Σ bónus_classe (para cada tag do alvo presente na lista de bónus do atacante)
dano_final = max(1, round(dano_bruto × mult_modificadores))
```
- Mínimo 1 garante que qualquer unidade causa progresso.
- `DamageCalculator` é uma função pura (sem estado) — 100% testável unitariamente.
- Classes de armadura são **tags** nas defs (`infantry`, `spear`, `archer`, `cavalry`, `mounted_archer`, `siege`, `building`, `wall`, `villager`, `hero`).

## 3. Ciclo de ataque (por unidade)
```
Idle/AttackMove ─► AcquireTarget ─► Approach (Navigation) ─► InRange?
   ▲                                                   │sim
   └──── alvo morto/perdido ◄── Cooldown ◄── Impact ◄── Windup
```
- `windup` (tempo até ao impacto) e `cooldown` vêm da `AttackDef` (`impact_time`, `cooldown`).
- O impacto acontece no tick calculado; a vista recebe `AttackStarted(entity, target, impact_tick)` e escolhe o frame de animação para coincidir.
- Se o alvo sair do alcance durante o *windup*: corpo-a-corpo cancela e persegue; à distância completa o disparo (projétil pode falhar).

## 4. Aquisição de alvos
- Corre a 5 Hz, escalonada por *buckets* de ID (cada unidade avaliada a cada 200 ms).
- Consulta `SpatialGrid` no raio de visão (filtrado por Vision quando existir nevoeiro).
- Pontuação: `prioridade_classe(atacante, alvo) + ameaça (alvo a atacar-me +) − distância × k`; prioridades por classe em dados.
- **Histerese:** só troca de alvo se o novo tiver pontuação > atual + margem (evita *target thrashing*).
- Posturas: Agressiva (persegue até perder visão), Defensiva (persegue ≤ 4 células e regressa), Manter Posição (só ataca em alcance), Passiva (nunca).
- Ataque-movimento: move em grupo e interrompe para combater qualquer inimigo adquirido; retoma depois.

## 5. Projéteis
- Entidades de simulação leves (`ProjectileState` em *pool*), sem física.
- Trajetória: tempo de voo = distância / velocidade do projétil; a vista desenha arco parabólico (só visual).
- Impacto: se o alvo estiver dentro de `hit_radius` do ponto de impacto previsto → acerta; senão, falha (unidades rápidas esquivam-se naturalmente). Opção de *lead* (mira antecipada) via tecnologia.
- Projéteis de cerco com área: dano decrescente do centro para a borda; **fogo amigo** só para cerco.

## 6. Edifícios em combate
- Edifícios são alvos com HP e armaduras próprias; alvos de corpo-a-corpo atacam a célula adjacente mais próxima.
- Edifícios defensivos (TC, torres, castelos) disparam flechas: nº de flechas = base + guarnição.
- Guarnição: unidades entram (removidas da grelha espacial), curam-se lentamente, saem por comando ou destruição.
- Edifícios com HP < 25% mostram fogo (visual); destruição deixa ruína temporária (visual, sem colisão).

## 7. Morte e limpeza
- HP ≤ 0 → evento `EntityDied` no passo de combate; entidade removida das grelhas no mesmo tick; ID nunca reutilizado.
- Recursos transportados por aldeões mortos perdem-se.
- A vista toca a animação de morte e deixa um cadáver que desaparece após 20 s (só apresentação, não gravado).

## 8. Efeitos especiais (catálogo fechado `EffectDef`)
| Efeito | Exemplo |
|---|---|
| `aura_stat` | Escaldo: +1 ataque a infantaria num raio |
| `low_hp_bonus` | Ulfhednar: +25% ataque abaixo de 50% HP |
| `loot_on_destroy` | Vikings: 10% do custo do edifício |
| `area_vs_tag` | Fogo Grego: área contra cerco |
| `range_near_tag` | Toxotes de Muralha: +1 alcance junto a muralhas |
Novos efeitos exigem revisão técnica; não se escreve código por civilização.

## 9. Desempenho
- Combate e aquisição usam `SpatialGrid`; sem `Area2D`.
- Escalonamento por buckets; cache de stats efetivos por (jogador, def).
- Projéteis em pool; a vista de projéteis também em pool (orçamento: 300 projéteis ativos).

## 10. Testes
| Teste | Critério |
|---|---|
| `DamageCalculator` — tabela de casos (armadura > ataque, bónus, mínimo 1, modificadores) | Valores exatos |
| Duelos 1v1 por par de classes (data-driven, de `GAME_BALANCE.md` §4) | Vencedor esperado; tempo dentro de ±10% do previsto |
| **Teste de counters**: batalhas de custo igual (ex.: 600 recursos de lanceiros vs cavalaria) | Counter vence com ≥ 40% do exército sobrevivente |
| Aquisição: unidade não troca de alvo mais de 1× por segundo em combate estável | Sem *thrashing* |
| Projéteis: alvo em movimento rápido perpendicular é falhado ≥ X% | Dentro da tolerância |
| Determinismo: mesma semente + mesmos comandos → mesmo resultado | Hash de estado igual |
| Benchmark: 100 vs 100 em combate | Tick p95 dentro do orçamento (TECHNICAL_ARCHITECTURE §12) |
