# Plano de Navegação, Pathfinding e Formações

Estado: proposta · Módulos: `scripts/navigation/`, `scripts/formations/` · ADR-003

## 1. Objetivos e requisitos
| Requisito | Alvo |
|---|---|
| Correção | Unidades chegam ao destino ou ao ponto alcançável mais próximo; nunca ficam presas > 3 s sem reagir |
| Escala | 100 unidades a pedir caminhos simultaneamente sem quebra de frame (MVP); 500 na v1.0 |
| Mapas | 96² a 160² células (testado até 256²) |
| Dinâmica | Construção/destruição de edifícios, muralhas, portões e árvores cortadas atualizam a navegação no mesmo tick |
| Grupos | Movimento de grupo coeso, sem "fila indiana" e sem amontoados no destino |

## 2. Modelo de grelha
- Uma célula lógica = um tile iso 64×32.
- `MapGrid` guarda por célula: terreno, `blocked` (edifício, árvore, rocha, água, jazida), `owner_building_id`, `region_id`.
- **Unidades não bloqueiam células**: várias unidades podem partilhar uma célula; o espaçamento é tratado por *steering* (§6). Isto evita *deadlocks* e replaneamento constante.
- Portões: bloqueados para inimigos, livres para o dono → duas vistas da grelha (ver §8).

## 3. Pathfinding global — `AStarGrid2D`
- Configuração: `diagonal_mode = ONLY_IF_NO_OBSTACLES` (sem cortar cantos), heurística octile, `jumping_enabled` avaliado no spike S4 (Jump Point Search acelera mapas abertos).
- Atualizações: `set_point_solid()` por célula ao colocar/remover obstáculos (barato, sem re-bake).
- Pós-processamento: suavização por linha de visão (*string pulling*) sobre a grelha para evitar ziguezagues.
- Caminho = lista de *waypoints* em coordenadas lógicas (float).

## 4. Regiões conectadas (evitar buscas impossíveis)
- `RegionMap`: *flood fill* que etiqueta componentes conectados de células livres. Recalculado localmente quando um obstáculo muda (incremental por área afetada; recálculo global ≤ 5 ms em 160² — a validar).
- Antes de pedir A*: se `region(origem) ≠ region(destino)`, o destino é substituído pela célula livre mais próxima **na região da origem** (BFS limitado). Evita o pior caso do A* (explorar o mapa inteiro em vão).
- Alvos que são edifícios/recursos: o destino é a célula livre adjacente ao footprint mais próxima da unidade.

## 5. Fila de pedidos com orçamento
- `PathRequestQueue`: pedidos entram com prioridade (ordem do jogador > IA > repath automático).
- Orçamento por tick: máx. N pedidos **ou** T ms (inicial: 1,5 ms a 20 Hz), o que ocorrer primeiro; o resto passa ao tick seguinte.
- Enquanto espera, a unidade começa a mover-se em linha reta para o destino (latência percebida ≈ 0).
- Cache: grupos partilham o caminho do líder (§7); pedidos idênticos (origem/destino na mesma célula no mesmo tick) são fundidos.

## 6. Movimento e steering local
- Seguimento: a unidade avança para o *waypoint* atual; avança quando a distância < 0,3 célula.
- **Separação:** forças de repulsão entre unidades próximas (consulta `SpatialGrid`), ponderadas pelo raio de cada unidade.
- **Unidades paradas cedem passagem:** uma unidade em movimento "empurra" unidades próprias inativas (estas deslocam-se ligeiramente).
- **Colisão com obstáculos:** a posição resultante nunca entra numa célula bloqueada (correção por eixo).
- **Deteção de bloqueio:** se o progresso em direção ao *waypoint* < 10% em 1,5 s → repath; após 3 tentativas → aceita a posição atual como destino e emite evento `UnitStuck` (registado em debug/telemetria).
- Unidades grandes (cerco, cavalaria): raio maior na separação; *clearance* no pathfinding fica como decisão T-05.

## 7. Formações e movimento de grupo
1. Seleção de N unidades recebe `FormationMove(destino, direção, formation_id)`.
2. É criado um `GroupState`: líder virtual no centroide, um único pedido de caminho centroide → destino.
3. `FormationDef` gera *slots* relativos (offsets em células) orientados pela direção final; ordem por classe: corpo-a-corpo à frente, distância atrás, cerco na retaguarda.
4. Atribuição unidade→slot: gulosa por distância (O(n²), n ≤ 60).
5. Em marcha: cada unidade segue o caminho do líder **com o seu offset**; se o offset cair numa célula bloqueada, usa o caminho do líder diretamente (comprime a formação em passagens estreitas).
6. Velocidade do grupo = velocidade da unidade mais lenta (opção: "marcha livre" sem sincronização).
7. No destino: slots bloqueados são substituídos pela célula livre mais próxima (espiral).
8. Ordem simples sem formação (`Move`) para grupos usa o mesmo mecanismo com formação "Compacta".

| Formação | Uso |
|---|---|
| Linha | Combate frontal, arqueiros |
| Caixa | Proteger unidades frágeis no centro |
| Dispersa | Reduzir dano de área |
| Coluna | Marcha em corredores/florestas |
| Compacta (implícita) | Ordem de movimento sem formação |

## 8. Casos especiais
- **Portões:** cada jogador tem a sua vista de solidez para portões (implementação: `AStarGrid2D` por jogador **só se** houver portões; alternativa: custo de peso infinito por dono). Decidir no M4 com medição.
- **Construção sobre unidades:** colocar um edifício expulsa unidades próprias do footprint (empurrão para a célula livre mais próxima); colocação inválida se houver inimigos.
- **Florestas cortadas:** árvore esgotada → célula livre → atualização de grelha e regiões.
- **Recolha:** aldeões vão para a célula adjacente livre mais próxima da fonte; fontes com `max_gatherers` distribuem posições à volta.
- **Ataque a edifícios:** ponto de ataque = célula adjacente livre mais próxima ao footprint; unidades à distância param ao entrar no alcance.

## 9. Debug obrigatório (cena `scenes/debug/`)
Overlays ativáveis por tecla: grelha e células bloqueadas, regiões (cores), caminhos ativos, slots de formação, unidades presas, contadores (pedidos/tick, ms gastos).

## 10. Testes e spike de desempenho (S4)
| Teste | Tipo | Critério |
|---|---|---|
| Caminho em mapa vazio, com paredes, labirinto, destino bloqueado, destino noutra região | Unitário | Caminho válido / ponto alcançável mais próximo |
| Atualização após colocar edifício no caminho | Integração | Repath em ≤ 2 ticks |
| 20 cenários fixos de movimento (`tests/fixtures/maps/nav_*.tres`) | Cenário | 100% chegam; 0 presas > 3 s |
| Grupo de 40 por passagem de 2 células | Cenário | Todos atravessam em ≤ 2× o tempo ideal |
| **S4**: 500 agentes headless com destinos aleatórios num mapa 160² | Performance | Tick médio e p95 medidos e reportados; decisão sobre GDExtension |
| **S4b**: 500 vistas animadas renderizadas | Performance (manual, PC de referência) | FPS medido e reportado |

## 11. Evolução prevista (só se as medições o justificarem)
1. Flow fields para grupos grandes com o mesmo destino (> 60 unidades).
2. HPA* (pathfinding hierárquico) para mapas > 192².
3. Port de steering + spatial hash para GDExtension C++.
