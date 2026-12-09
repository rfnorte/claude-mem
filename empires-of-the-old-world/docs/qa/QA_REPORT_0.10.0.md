# Relatório de QA — Empires of the Old World 0.10.0 (F1★j, brief "Fase 11")

Data: 2026-12-09 · Motor: Godot 4.7.2-stable (Compatibility) · Alvo: Windows 10/11 x64 (ZIP portátil)

## 0. Veredicto
**Release candidate do âmbito atual: 0 bloqueadores e 0 críticos em aberto** (critério acordado no início da fase).
Encontrado e corrigido 1 bloqueador (D-01) e 1 defeito maior (D-02); ficam abertos 3 defeitos menores (D-03..D-05), sem impedir o jogo.

**Reserva obrigatória:** o `.exe` não foi executado num Windows real. O Wine deste contentor está avariado (R-14) e o CI com runner
Windows está inativo (R-13). O pacote só deve ser distribuído depois da verificação manual da §7.
A 0.10.0 **não** é o jogo completo do GDD: as lacunas estão na §8.

## 1. Âmbito e método
- **Âmbito:** tudo o que está implementado até à F1★i:
  - Batalha Livre contra IA: 4 civilizações, 5 tipos de mapa e Continental, IA Fácil/Normal/Difícil;
  - campanhas: capítulos I–II das 4 campanhas;
  - gravação, menus, opções e créditos.
- **Severidades** (TESTING_STRATEGY §7):
  - **Bloqueador** — impede jogar ou distribuir;
  - **Crítico** — perda de dados ou falha frequente;
  - **Maior** — degrada claramente a experiência;
  - **Menor** — contornável ou raro;
  - **Cosmético**.
- **Ambiente:**
  - contentor Linux de 4 núcleos, headless;
  - xvfb com llvmpipe (renderização por software) para os testes gráficos;
  - os FPS medidos aqui **não** representam uma GPU real.

## 2. Matriz de testes (categorias do brief)
| Categoria | Como | Resultado |
|---|---|---|
| Funcionais | Suite GUT: unidade, cenário e integração na cena real; smoke do jogo real com 80 verificações (menu, opções, créditos, partida, HUD, unidades, economia, combate, civilizações, IA, gravação, pausa, continuar, fim, sair) | `run_tests.sh` 610/610 testes em 97 scripts (10 602 asserts, 122 s); `check_console.sh` limpo (import, lint 0 violações, testes, smoke com 80 verificações).; smoke 80/80, 0 erros do motor |
| Integração | `tests/integration/` (57 app + 9 apresentação): fluxo completo, opções, créditos, campanha, investigação, gravar/carregar pela UI | incluídos acima, verdes |
| Regressão | Suite completa a cada mudança; fotografia de balanceamento; gravação de exemplo v7; paridade de dados no pacote (novo: `export_parity.gd`); teste de propriedade do `RegionMap` (novo) | verdes; paridade 138 recursos, 0 diferem |
| Navegação | 14 testes unitários e 15 cenários (ilhas, cercos, congestionamento, edifícios a meio do caminho); RegionMap incremental com 600 edições aleatórias contra o recálculo total; invariante de unidades paradas nas sessões longas | verdes; 0 unidades presas ≥ 90 s; 2 avisos de congestionamento (D-03) |
| IA | 35 testes unitários e 7 cenários; soak de 6 × 60 min com 6 mapas e 6 pares de dificuldade; `bench_ai` | 6/6 sessões sem defeitos; 4 vitórias por conquista (37–55 min); 2 sessões chegam aos 60 min sem vencedor; 15 avisos de IA calada/congestionamento analisados (D-03, D-04) |
| Gravação | 12 unitários de persistência e 6 cenários: corrupção, `.bak`/`.bad`, migração v1→v7, continuação a meio; `bench_save`; autosave a cada 5 min durante a sessão gráfica | verdes; autosaves de 10–11 ms na sessão gráfica |
| Performance | `bench_units`, `bench_economy`, `bench_combat`, `bench_ai`, `bench_hud`, `bench_unit_view`, `bench_world`, `bench_regions` (novo); perfil por sistema dos picos de tick | ver §5 |
| Resolução | Capturas da UI em 1280×720, 1920×1080, 2560×1440 e 3840×2160: 17 ecrãs por resolução, incluindo créditos e opções novas | sem cortes nem sobreposições; opções cabem a 720p |
| Sessões prolongadas | `run_long_sessions.gd` (6 × 60 min, headless) e `--qa-session=30` (jogo real em janela, partidas encadeadas) | ver §6 |

## 3. Verificações pedidas
| Verificação | Instrumento | Resultado |
|---|---|---|
| Memory leaks | Objetos antes e depois de cada partida (soak); nós, órfãos e objetos por início de partida (sessão gráfica); `check_console.sh` falha com "leaked" | 0 fugas: objetos +0 após cada uma das 6 partidas (1727); memória estática estável (43–50 MiB aos 60 min); 0 órfãos na sessão gráfica; nenhum "leaked" na consola |
| Erros de scripts | `check_console.sh`: import, lint, suite e smoke, falha com qualquer ERROR ou WARNING; consola das sessões longas | 0 |
| Falhas de carregamento | Paridade de dados projeto ↔ pacote (novo) e smoke do pacote release; testes de gravação corrompida e migração | **D-01** encontrado e corrigido; agora 0 |
| Comportamentos anormais da IA | `QAInvariants`: IA calada ≥ 120 s, com contexto (decisão, stock, aldeões inativos) | 0 IA bloqueada (com aldeões inativos); avisos de IA Fácil a poupar para a era (D-04) |
| Unidades bloqueadas | `QAInvariants`: ordem ativa sem sair da célula (30 s = aviso, 90 s = defeito) | 0 defeitos; 2 avisos que se resolvem sozinhos (D-03) |
| Recursos incorretos | `QAInvariants`: stock em 0..limite, fontes ≥ 0, população ≤ máximo; conservação em `bench_economy` ("ok") | 0 |
| Falhas nas condições de vitória | `QAInvariants`: jogador sem unidades nem edifícios tem de ser derrotado em 60 ticks; testes de vitória e derrota | 0 |
| Problemas de interface | Capturas a 4 resoluções; testes de UI (34) e de fluxo | 0 novos; ecrã Créditos e 3 opções novas verificados |

## 4. Defeitos encontrados
| ID | Severidade | Descrição | Estado | Correção e regressão |
|---|---|---|---|---|
| D-01 | **Bloqueador** | No pacote exportado, as 8 missões perdiam as linhas do mapa e o mapa de campanha perdia etiquetas, posições e capítulos (também símbolos de legenda e um `spawn_scale`). Causa: a conversão texto → binário do exportador esvazia `PackedStringArray`/`PackedVector2Array`. Existia desde a F9 e era invisível nos testes, que correm no projeto. | **Corrigido** | `export/convert_text_resources_to_binary=false` (ADR-070); `tests/tools/export_parity.gd` corre em cada export (13 recursos diferiam, agora 0 em 138); smoke release 80/80 |
| D-02 | Maior | Engasgos de 46–107 ms, um a cada poucos segundos, mesmo com 12 unidades: o `RegionMap` recalculava o mapa inteiro sempre que uma árvore era abatida ou uma fundação colocada | **Corrigido** | `RegionMap` incremental com cache (ADR-071); 3 testes novos, incluindo o de propriedade; `bench_regions.gd`; picos > 20 ms em 25 min passaram de 163 para 0 e de 133 para 0 |
| D-03 | Menor | Unidades 30–35 s à espera atrás de aliadas paradas a combater num corredor de 1 célula (fiordes, continental); resolvem-se sozinhas | Aberto (T-50) | aviso `congestion` nas sessões longas |
| D-04 | Menor | A IA Fácil fica 120 s ou mais sem comandos enquanto poupa para a era, sem aldeões inativos; o jogador vê um adversário parado | Aberto (T-52), por desenho | aviso `ai_silent`; `ai_stalled` (com inativos) é defeito e não ocorreu |
| D-05 | Menor | Cenário sintético "250 unidades dispersas": p95 de 9,3 ms, acima do orçamento VS de 8 ms; nas partidas reais o tick médio é ≤ 3,5 ms. Picos isolados de 21–37 ms em fim de partida com exércitos grandes: 3 janelas de 5 min em 6 h, cerca de 1 fotograma perdido cada | Aberto (T-51) | `bench_units` |

Defeitos conhecidos de fases anteriores, sem alteração: T-39..T-49 (ROADMAP e TECHNICAL_ARCHITECTURE §15).

## 5. Otimização guiada por medição
Regra: medir cada área e só alterar o que estava fora do orçamento ou era um *hot path* claro.

| Área | Medição | Antes | Depois | Ação |
|---|---|---|---|---|
| Pathfinding / navegação | Picos de tick em IA vs IA (25 min, 2 mapas) | 163 e 133 ticks > 20 ms; pior 46–107 ms | 0 e 0; pior sistema ≤ 9,5 ms | **RegionMap incremental** (ADR-071) |
| Pathfinding (recálculo total) | `bench_regions` (fiordes) | 128²: 32,7 ms · 256²: 131 ms | 128²: 1,8 ms · 256²: 6,5 ms | Cache de transitabilidade e fila fixa |
| Atualização de entidades | `bench_units`, 500 dispersos, p95 | 14,6 ms | 12,7 ms | Efeito do RegionMap; mais nada fora do orçamento a 2 jogadores (≤ 400 unidades) |
| Gestão de recursos (economia) | `bench_economy`, 500 aldeões, p95 | 16,2 ms | 12,5 ms | Idem; custo médio de ≈ 4,8 ms no `EconomySystem` fica para o v1.0 (T-15) |
| Combate | `bench_combat`, 500 unidades, p95 | 10,05 ms | 10,38 ms (ruído) | Dentro do orçamento (12 ms); sem alteração |
| IA | `bench_ai`, pico por atualização (Difícil) | 30,2 ms | 17,5 ms | Efeito do RegionMap |
| Rendering | `bench_world` (nós e geração da vista), `bench_hud` | Vista 128²: 64 ms uma vez, 4 020 nós; refresh do HUD ≤ 0,4 ms | — | Dentro do orçamento; FPS em llvmpipe não representativos (validar em GPU, §7) |
| Animações | `bench_unit_view` | Refresh das vistas: 0,5 / 1,2 / 2,3 ms com 100 / 250 / 500 unidades | — | Dentro do orçamento; sem alteração |
| Efeitos | Revisão de código | Projéteis, barras e textos flutuantes num único `_draw`, sem nós por efeito, com limite (24 textos) | — | Nada a otimizar (sem *pooling* necessário) |
| Gestão de recursos (memória) | Sessões longas | Recursos carregados constantes (351–368 por partida); memória estática estável entre partidas | — | Sem fugas |

Os números "antes" e "depois" são da mesma máquina e da mesma semente. Os resultados das simulações são idênticos: os mesmos recursos
recolhidos e os mesmos vencedores aos mesmos minutos. A otimização não mudou o comportamento.

## 6. Sessões prolongadas
### 6.1 Headless, 6 × 60 min IA vs IA (`run_long_sessions.gd`, mapas 128²)
| # | Mapa | Dificuldades | Vencedor | Defeitos | Avisos | Tick médio / pior aos 60 min (ms) | Memória estática aos 60 min (MiB) | Objetos após a partida |
|---|---|---|---|---|---|---|---|---|
| 1 | Danúbio | Normal × Normal | P2 aos 49:24 | 0 | 1 `ai_silent` | 2,36 / 12,4 | 45,0 | +0 |
| 2 | Fiordes | Difícil × Fácil | — (60 min) | 0 | 1 `congestion`, 1 `ai_silent` | 1,56 / 11,8 | 50,1 | +0 |
| 3 | Rio Amarelo | Difícil × Difícil | P1 aos 54:56 | 0 | 2 `ai_silent` | 3,19 / 15,0 | 45,9 | +0 |
| 4 | Colinas da Anatólia | Fácil × Normal | P1 aos 51:46 | 0 | 3 `ai_silent` | 0,89 / 5,0 | 43,3 | +0 |
| 5 | Arena | Normal × Difícil | P1 aos 37:52 | 0 | 2 `ai_silent` | 2,39 / 24,6 | 47,2 | +0 |
| 6 | Continental | Fácil × Fácil | — (60 min) | 0 | 4 `ai_silent`, 1 `congestion` | 1,15 / 6,4 | 44,6 | +0 |

**Totais:** 6 sessões de 60 min (6 h de jogo simulado) em 535 s; 0 sessões falhadas, 0 defeitos e 15 avisos.
Os vencedores e os minutos de vitória são iguais aos da corrida anterior à otimização: o determinismo foi preservado.

**Antes vs depois:**
- pior tick em 6 h: 106,7 → 37,1 ms;
- janelas de 5 min com pior tick acima de 20 ms: 3 em 72, todas em fim de partida com exércitos grandes (sessões 4 e 5): 37,1, 20,8 e 24,6 ms;
- objetos após cada partida: 1727 (+0);
- os 2 `stuck_unit` da corrida anterior eram congestionamentos: com o limiar de 90 s não houve nenhum.

### 6.2 Sessão gráfica, 30 min reais a ×3 (`--qa-session=30 --qa-speed=3`, 1920×1080, xvfb)
Segunda corrida, já com a medição estabilizada (ver §6.3); a primeira corrida deu os mesmos valores de FPS, memória e nós.

| Min real | Partida | Min de jogo | Entidades | FPS | Pior fotograma (ms) | Memória estática (MiB) | Vídeo (MiB) | Nós | Órfãos |
|---|---|---|---|---|---|---|---|---|---|
| 2 | 1 | 6,0 | 28 | 44 | 149,4* | 84,6 | 63,1 | 5095 | 0 |
| 10 | 1 | 29,9 | 105 | 34 | 48,7 | 87,9 | 67,3 | 5385 | 0 |
| 12 | 1 | 35,9 | 92 | 33 | 48,0 | 87,9 | 68,0 | 5239 | 0 |
| 14 | 2 | 1,6 | 16 | 48 | 147,4* | 85,4 | 63,1 | 5084 | 0 |
| 24 | 2 | 31,6 | 96 | 38 | 44,5 | 88,9 | 67,3 | 5410 | 0 |
| 28 | 3 | 3,3 | 19 | 44 | 144,1* | 85,6 | 63,1 | 5095 | 0 |
| 30 | 3 | 9,3 | 41 | 40 | 145,6* | 86,4 | 63,1 | 5236 | 0 |

\* Janela que inclui a criação de uma partida (geração do mapa e construção da vista, cerca de 150 ms uma vez) ou o arranque.

**Veredicto:** 3 partidas completas até à vitória; objetos no início de cada partida 3200 → 3389 → 3389 (**+0** a partir do 2.º início);
0 órfãos; nós entre 5084 e 5410, sem tendência; memória estática entre 84,6 e 88,9 MiB, que volta ao mesmo nível a cada partida;
autosaves de 10–16 ms; **PASSED**.

**Leitura dos FPS:** 33–48 FPS em llvmpipe, renderização por software no CPU, a 1920×1080 com o jogo a ×3. Não representam uma GPU real.
O orçamento de 60 FPS é verificado na máquina Windows (§7).

**Consola:** 3 linhas de aviso, todas do ambiente xvfb: V-Sync não suportado e sem dispositivo de áudio ALSA, com recurso ao *driver* nulo.
Nenhum ERROR ou WARNING do jogo.

### 6.3 Ciclo de partidas: 12 partidas encadeadas (`--qa-session=12 --qa-speed=8 --qa-match=1`)
A primeira sessão gráfica de 30 min terminou **FAILED** pelo critério de fugas: objetos no início de cada partida 3200 → 3397 → 3513
(+313 contra a folga de 200), com 0 órfãos e nós e memória estáveis entre partidas.

**Investigação:**
- a medição era feita no mesmo fotograma em que o jogo voltava ao menu, com nós ainda por libertar (`queue_free`);
- a primeira partida deixa estado que é reutilizado e não cresce: a tabela do relatório no ecrã de fim de partida (cerca de 58 nós),
  substituída em cada partida.

**Correção da ferramenta (não do jogo):**
- o início de cada partida é medido 10 fotogramas depois de chegar ao menu, com o detalhe de objetos, nós e recursos;
- o crescimento conta a partir do 2.º início;
- são precisos pelo menos 3 inícios para haver veredicto;
- `--qa-match` encurta as partidas para exercitar muitos ciclos de criação e destruição.

**Resultado:** 12 partidas, passando pelo ecrã de fim e pelo menu; em cada início, a partir do 2.º, 3338 objetos, 539 nós e
462 recursos (**+0**); 0 órfãos; **PASSED**.

## 7. Verificação manual em Windows (obrigatória antes de distribuir)
Numa máquina Windows 10/11 x64 (idealmente o PC de referência, TECHNICAL_ARCHITECTURE §12.1):
1. Verificar o ZIP: `certutil -hashfile EmpiresOfTheOldWorld-0.10.0-windows-x64.zip SHA256` = valor do `.sha256`.
2. Extrair para uma pasta sem acentos e outra com acentos/espaços (ex.: `C:\Jogos\Império Antigo\`).
3. Abrir o `.exe`: SmartScreen → "Mais informações" → "Executar mesmo assim". Confirmar o ícone (explorador, barra de tarefas) e as
   Propriedades → Detalhes (versão 0.10.0.0).
4. Ver o ecrã inicial e o menu; abrir Créditos (licenças) e Opções.
5. Nas Opções: mudar ecrã inteiro/janela, resolução, escala, limite de fotogramas, velocidade da câmara e idioma; Aplicar; reiniciar e
   confirmar que ficaram gravadas.
6. Batalha Livre (Normal, Danúbio) 15 min: recolher, construir, treinar, atacar. F12 para ver os FPS, que devem ficar ≥ 60 em 1080p.
7. F5 e depois F9; gravar num slot com acentos no nome; voltar ao menu → Carregar.
8. Campanha → Bizantinos → capítulo I ("O Cerco de Niceia"): o mapa tem de ser o desenhado para a missão e igual à captura de
   `tools/capture_world.sh … -- --capture-campaign`, **não** um mapa gerado ao acaso (regressão de D-01); o diálogo de abertura aparece.
9. Sessão longa: `EmpiresOfTheOldWorld.exe -- --qa-session=30` e depois ver `%APPDATA%\EmpiresOfTheOldWorld\logs\` (linhas
   `qa_session`, resultado PASSED).
10. Fechar e confirmar `%APPDATA%\EmpiresOfTheOldWorld\` (settings, saves, logs); desinstalar apagando a pasta.

Registar o resultado (PC, GPU, FPS, problemas) no DEVELOPMENT_LOG. Só depois R-14 fecha.

## 8. Limitações conhecidas da 0.10.0
- **Âmbito do GDD por fazer:**
  - nevoeiro de guerra, muralhas, portões e torres;
  - áudio e música;
  - capítulos III–IV das campanhas;
  - arte final (a arte de unidades e edifícios é provisória);
  - Mercado, Maravilha, mais de 2 jogadores e tutorial.
- **Distribuição:**
  - executável não assinado (aviso SmartScreen);
  - sem instalador;
  - executado em Windows real apenas depois da §7.
- **Jogo:**
  - congestionamento em corredores estreitos (D-03);
  - IA Fácil passiva enquanto poupa (D-04);
  - a IA não usa unidades de apoio (T-44);
  - limitações das missões T-39..T-42 e T-49.
- **Técnicas:**
  - p95 sintético com 250 dispersos (D-05);
  - custo médio da economia a 500 aldeões (T-15);
  - scripts acima de 300 linhas (T-48).
- **Medições:** sem medição de FPS numa GPU real (llvmpipe) nem no PC de referência.

## 9. Artefactos
- `builds/release/EmpiresOfTheOldWorld-0.10.0-windows-x64.zip` e `.sha256`: gerados por `tools/package_windows.sh`, não versionados.
- Conteúdo do ZIP:
  - `EmpiresOfTheOldWorld.exe` (PCK embebido);
  - `LEIA-ME.txt`, `README.txt`, `CREDITS.txt`;
  - `THIRD_PARTY_LICENSES.txt` (Godot MIT + 102 componentes + 19 textos de licença).
- Licenças dos assets: todo o conteúdo é original e gerado pelas ferramentas do projeto (CREDITS.md). O único código de terceiros
  distribuído é o Godot Engine. O GUT é excluído da build.
