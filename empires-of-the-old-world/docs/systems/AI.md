# Plano de Inteligência Artificial

Estado: proposta · Módulo: `scripts/ai/` · Dados: `data/ai_profiles/`, `data/build_orders/`

## 1. Princípios
1. **Paridade:** a IA atua apenas através de `Command`s, sujeitos às mesmas validações que o jogador.
2. **Perceção justa:** a IA consulta o mundo através de um `AIKnowledge` filtrado por Vision (não vê através do nevoeiro). Exceção explícita: dificuldade Imperial pode ter `omniscient = true` (declarado ao jogador).
3. **Data-driven:** dificuldade, estilo e build orders são dados (`AIProfileDef`, `BuildOrderDef`), não ramos de código.
4. **Barata:** decisões estratégicas a 1 Hz; táticas a 2–4 Hz; nunca por frame. Orçamento: ≤ 1 ms por IA por tick médio.
5. **Testável e observável:** cada decisão regista o motivo (log de debug) e as métricas da IA são testadas em partidas headless.

## 2. Arquitetura

```
AIPlayer (1 por oponente)
 ├── AIKnowledge     — memória: entidades vistas, última posição conhecida, ameaças, recursos conhecidos
 ├── StrategyManager — objetivos de alto nível (Utility AI): Economizar · Avançar de Era · Atacar · Defender · Expandir
 ├── EconomyManager  — alocação de aldeões por recurso (percentagens alvo), produção contínua de aldeões, casas
 ├── BuildManager    — executa BuildOrderDef na abertura; depois pedidos dos outros managers
 ├── BasePlanner     — escolhe locais de construção (pontuação por células candidatas)
 ├── MilitaryManager — composição do exército (counters), produção, grupos, ataque/retirada
 ├── DefenseManager  — deteta ameaças na base, reúne defensores, aldeões fogem/guarnecem
 └── ScoutManager    — exploração inicial e periódica (com nevoeiro)
```
- Managers comunicam através de um **quadro de pedidos** (`AIBlackboard`): pedidos de construção/treino com prioridade; um *arbiter* aloca recursos por prioridade.
- Comportamento individual de unidades continua na FSM das unidades (Units); a IA dá ordens de grupo.

## 3. Estratégia (Utility AI)
Cada objetivo tem uma função de pontuação sobre o estado conhecido, por exemplo:
- `AvançarEra = f(recursos ≥ custo, nº aldeões ≥ alvo_da_era, ameaça baixa)`
- `Atacar = f(força_exército / força_inimiga_estimada, tempo desde último ataque, perfil.agressividade)`
- `Defender = f(ameaça_na_base)` — sobrepõe-se aos outros quando alta.
O objetivo com maior pontuação define as prioridades dos managers. Pesos vêm do `AIProfileDef`.

## 4. Construção de base (BasePlanner)
- Candidatos: células num anel à volta do TC/depósitos; pontuação = proximidade a recursos relevantes + não bloquear caminhos de recolha + compacidade + distância a inimigos.
- Regras: deixar corredor de 1 célula entre edifícios, depósitos junto às fontes, casas na periferia, edifícios militares em direção ao inimigo (se conhecido).
- Cache de candidatos invalidada quando o mapa muda na área.

## 5. Militar
- Composição: tabela de counters (de GAME_BALANCE.md) → contra a composição inimiga observada, escolher a mistura de unidades disponível na árvore da civilização.
- Ataque quando `força_relativa ≥ limiar(perfil)`; alvo: base inimiga conhecida (prioridade a aldeões e depósitos para Difícil).
- Retirada quando perde > X% do grupo (perfil) ou força relativa < 0,7.
- Micro por dificuldade: retirar unidades feridas (Difícil), focar alvos frágeis, manter arqueiros atrás (via formação Linha).

## 6. Dificuldade (`AIProfileDef`)
| Parâmetro | Fácil | Normal | Difícil | Imperial |
|---|---|---|---|---|
| Tempo de reação (s) | 6 | 3 | 1,5 | 1 |
| Ações por minuto (limite) | 20 | 45 | 90 | 120 |
| Alvo de aldeões | 20 | 35 | 50 | 60 |
| Eficiência de alocação | baixa | média | alta | alta |
| Limiar de ataque (força relativa) | 2,0 | 1,4 | 1,1 | 1,0 |
| Usa counters | não | básicos | sim | sim |
| Micro | não | não | básico | básico |
| Bónus económico | 0% | 0% | 0% | +20% (declarado) |
| Omnisciente | não | não | não | opcional |

## 7. IA de campanha
- Missões podem atribuir um `AIProfileDef` próprio e **diretivas** via triggers: `defend_area`, `attack_wave(at, composition)`, `patrol(path)`, `stop_economy`, `set_aggression`.
- A IA de campanha é a mesma IA com diretivas que sobrepõem objetivos — não há uma segunda IA.

## 8. Ferramentas de debug
Overlay por IA: objetivo atual e pontuações, pedidos no blackboard, alocação de aldeões vs alvo, grupos militares e alvos.
Log estruturado por decisão (ativável), útil para testes e afinação.

## 9. Testes
| Teste | Critério |
|---|---|
| Unitários de pontuação (estados sintéticos → objetivo esperado) | Objetivo correto |
| BasePlanner: nunca bloqueia o TC nem fontes; nunca coloca em célula inválida | 0 violações em 50 mapas gerados |
| **Soak test**: 20 partidas IA vs IA headless × 25 min de jogo, sementes fixas | 0 erros/avisos, 0 IA paradas (> 60 s sem comandos com recursos disponíveis) |
| Métricas por dificuldade (Normal) | Era II entre 9–13 min; ≥ 25 aldeões aos 12 min; 1.º ataque antes dos 16 min |
| Paridade | Contador de comandos rejeitados da IA < 2% |
| Desempenho | ≤ 1 ms/tick por IA (média), ≤ 4 ms (p99) |
