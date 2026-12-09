# Empires of the Old World

RTS isométrico em pixel art 16-bit para Windows, desenvolvido em **Godot 4.7.2 + GDScript tipado**.
Modos: Campanha histórica e Batalha Livre contra IA. Civilizações: Bizantina, Viking, Mongol e Chinesa.

> **Estado:** M1 — Fundação técnica. F0.1 (Fundação Godot) concluída. **F1★ (motor de mundo isométrico) em revisão**: mapas gerados
> 16²–256² com 6 terrenos e obstáculos, câmara com zoom inteiro e limites, ordenação de profundidade, seleção de células e overlays de debug.
> **F1★b (unidades e navegação) em revisão**: aldeões de teste com seleção (clique, caixa, grupos), ordens de movimento por comandos,
> A* com regiões, reserva de células e resolução de congestionamento, animações em 8 direções; medido até 500 unidades.
> **F1★c (economia e construção) em revisão**: comida, madeira, pedra e ouro; recolha em árvores, minas, campos e caça; depósitos;
> construção por etapas com validação, custos e cancelamento; casas e limite populacional; Paço da Vila.
> **F1★d (sistema militar e combate) em revisão**: infantaria, arqueiros, cavalaria e cerco produzidos em Quartel, Campo de tiro, Estábulo
> e Oficina de cerco (filas, custos, tempos, ponto de reunião); ataque corpo-a-corpo e à distância, armaduras, bónus entre categorias,
> aquisição de alvos, perseguição, recuo, morte e destruição de edifícios; cor de equipa, barras de vida e projéteis visíveis. Ainda sem IA.
> **F1★e (civilizações e tecnologia) em revisão**: Bizantinos, Vikings, Mongóis e Chineses em dados (bónus, edifício e unidade exclusivos,
> tecnologias exclusivas, lacunas, arquitetura própria); eras Fundação → Expansão → Império → Hegemonia; investigação com custos, tempos e
> pré-requisitos; melhorias de linha; árvore tecnológica; regressão de balanceamento por fotografia dourada.
> **F1★f (inteligência artificial) em revisão**: adversário IA Fácil/Normal/Difícil que joga uma partida completa só com comandos e
> com nevoeiro (economia, construção, eras, investigação, exército, defesa, exploração, ataques), seis estados estratégicos visíveis no HUD,
> dificuldade sem vantagens; vitória/derrota por eliminação; soak test de 20 partidas e benchmark de CPU.
> **F1★g (identidade visual e interface) em revisão**: pele própria em pixel art (fonte bitmap original, molduras, 56 ícones, 89 retratos)
> à escala inteira; menu, configuração de batalha com fichas das civilizações, pausa, opções, ecrã final com estatísticas; HUD final com
> minimapa, grelha de ordens com atalhos, fila, notificações e feedback animado; testado em 720p, 1080p, 1440p e 4K.
> **F1★h (campanha histórica) em revisão**:
> - **Quatro campanhas**, uma por civilização: Basílio II, Harald Hardrada, Subutai e Yue Fei.
> - **Estrutura:** quatro capítulos por campanha e **uma missão jogável em cada**:
>   - O Cerco de Niceia;
>   - Fuga de Stiklestad;
>   - A Perseguição dos Merkits;
>   - As Cinzas de Kaifeng.
> - **Missões definidas em dados:** objetivos principais e secundários, triggers, diálogos com retratos, eventos históricos e Códex.
> - **História:** separação entre facto documentado, tradição e liberdade criativa, com fontes.
> - **Progressão:** perfil com desbloqueios.
> **F1★i (gravação e conteúdo) em revisão**:
> - **Gravação:** 10 slots manuais, gravação rápida (F5/F9) e autosave rotativo, com metadados, versão, verificação de integridade e
>   recuperação de ficheiros danificados; a partida retoma exatamente onde ficou (combates, construções, unidades em marcha, missões).
> - **Civilizações completas:** linha do Arqueiro Montado e uma unidade especial por civilização (Toxotes de Muralha, Escaldo e Mensageiro do Yam com efeitos de apoio; Bombarda Trovão de cerco).
> - **Batalha livre:** cinco tipos de mapa (Planícies do Danúbio, Fiordes, Vale do Rio Amarelo, Colinas da Anatólia, Arena) com inícios em espelho.
> - **Campanha:** capítulo II jogável nas quatro campanhas (Crisópolis, O Funeral de Harald, O Desfiladeiro de Juyong, O Monte da Cabeça de Boi).
> **F1★j (QA e lançamento Windows) em revisão — versão 0.10.0**:
> - **QA:** relatório em `docs/qa/QA_REPORT_0.10.0.md` (9 categorias de teste, defeitos por severidade, limitações conhecidas);
>   sessões longas de 6 × 60 min IA vs IA com invariantes e sessão gráfica de 30 min sem fugas.
> - **Correções:** dados das missões vazios no pacote exportado (bloqueador) e engasgos de 46–107 ms ao abater árvores ou construir.
> - **Lançamento:** ícone, ecrã inicial, ecrã Créditos com as licenças do motor, novas opções (fotogramas, câmara) e ZIP portátil para Windows.

## Começar
1. Instalar **Godot 4.7.2-stable** (e os *export templates* 4.7.2 para gerar builds).
2. Abrir `project.godot` no editor e correr (F5) — abre o menu principal (Nova partida → configuração de batalha: civilização, adversário,
   dificuldade, mapa e semente; Continuar, Opções, Sair). F10 mostra as ferramentas de debug (painel "Mundo (debug)" para gerar outro
   mapa; F1–F4 para os overlays).
   A partida começa com o Paço da Vila, 3 aldeões, recursos e veados por perto: selecione aldeões (ou o botão de aldeões inativos) e use a
   grelha de ordens (Q Construir → edifício → clicar no mapa; W Recolher → clicar numa fonte) ou o clique direito contextual. Shift+F5–F7 mostram caminhos/reservas/regiões.
   Combate: no painel "Mundo (debug)" (F10), "Exército próprio"/"Exército inimigo" criam exércitos mistos de teste; clique direito num inimigo ataca,
   R recua; selecione um Quartel concluído para treinar unidades e use o clique direito para o ponto de reunião.
   Civilizações: escolha a sua e a do adversário no menu (ou `-- --civ=mongol --enemy-civ=chinese`); "Árvore tecnológica" (botão junto da
   era, ao centro da barra superior) mostra bónus, exclusivos, lacunas e tecnologias; selecione o Paço da Vila ou outro edifício para investigar (o tooltip explica o que falta).
   IA: escolha a dificuldade no menu ("Adversário (IA)": Nenhum, Fácil, Normal, Difícil; ou `-- --ai=hard`); o adversário (jogador 2) começa
   no lado oposto do mapa e o estado dele aparece nas estatísticas. A partida acaba quando um dos lados perde todas as unidades e edifícios.
   Campanha: menu principal → Campanha → escolher a civilização → no mapa de campanha, clicar num capítulo disponível (I; o II abre ao vencer o I) → briefing (personagens,
   notas históricas, dificuldade) → Iniciar. Na missão, `O` mostra/esconde os objetivos; Espaço/Enter avança os diálogos, Esc salta-os.
   O Códex abre-se no ecrã de campanhas. O progresso fica em `user://profiles/default/` (`-- --profile=<id>` usa outro).
   Gravação: F5 grava rápido e F9 carrega; pausa → Gravar para um slot com nome; menu principal → Carregar. Autosave nas Opções.
3. Testes e verificação da consola (Linux/macOS/Git Bash):
   ```bash
   tests/tools/check_console.sh                 # import + lint + 610 testes + smoke
   tools/export.sh windows                      # builds/windows/EmpiresOfTheOldWorld.exe (+ paridade de dados e smoke)
   ```
   Num terminal Windows: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json`.

## Distribuição Windows (F11)
`tools/package_windows.sh` gera `builds/release/EmpiresOfTheOldWorld-<versão>-windows-x64.zip` (+ `.sha256`): o executável
(ícone e versão embutidos, PCK incluído), `LEIA-ME.txt`/`README.txt` (instalação, SmartScreen, dados em `%APPDATA%`, desinstalação),
`CREDITS.txt` e `THIRD_PARTY_LICENSES.txt` gerado a partir do próprio motor. O executável não é assinado. Antes de distribuir, fazer a
verificação manual em Windows de `docs/qa/QA_REPORT_0.10.0.md` §7.

## Documentação

| Documento | Conteúdo |
|---|---|
| [docs/GDD.md](docs/GDD.md) | Game Design Document: visão, modos, economia, unidades, civilizações, UI, decisões em aberto |
| [docs/TECHNICAL_ARCHITECTURE.md](docs/TECHNICAL_ARCHITECTURE.md) | Viabilidade, camadas, estrutura de pastas, módulos, dados, gravação, desempenho, ADRs |
| [docs/systems/ISOMETRIC.md](docs/systems/ISOMETRIC.md) | Estratégia e implementação isométrica: coordenadas, terrenos, ordenação, câmara, picking, debug |
| [docs/systems/NAVIGATION.md](docs/systems/NAVIGATION.md) | Pathfinding A*, regiões, ocupação de células, congestionamento, ordens de grupo, benchmarks |
| [docs/systems/COMBAT.md](docs/systems/COMBAT.md) | Modelo de dano, ciclo de ataque, aquisição, projéteis, produção militar, interface de combate, desempenho |
| [docs/systems/ECONOMY.md](docs/systems/ECONOMY.md) | Recolha, depósitos, mercado, população, construção |
| [docs/systems/AI.md](docs/systems/AI.md) | Arquitetura e dificuldades da IA |
| [docs/systems/CAMPAIGN.md](docs/systems/CAMPAIGN.md) | Missões, triggers, narrativa, progressão |
| [docs/TESTING_STRATEGY.md](docs/TESTING_STRATEGY.md) | Pirâmide de testes, consola, CI, gate de revisão |
| [docs/ART_GUIDELINES.md](docs/ART_GUIDELINES.md) | Especificações visuais, paleta, animação, inventário, pipeline |
| [docs/GAME_BALANCE.md](docs/GAME_BALANCE.md) | Valores v0, fórmulas, counters, KPIs |
| [docs/HISTORICAL_REFERENCE.md](docs/HISTORICAL_REFERENCE.md) | Base histórica, campanhas propostas, fontes, glossário |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Milestones M0–M7, fases do MVP, critérios de aceitação, riscos |
| [docs/DEVELOPMENT_LOG.md](docs/DEVELOPMENT_LOG.md) | Registo de fases e decisões |
| [CLAUDE.md](CLAUDE.md) · [.claude/rules/](.claude/rules/) | Instruções e regras para desenvolvimento com Claude Code |
| [CREDITS.md](CREDITS.md) | Licenças de terceiros (Godot, GUT); fonte e arte de UI próprias |

## Nota sobre a localização do projeto
O projeto está temporariamente numa subpasta do repositório `claude-mem` (único repositório disponível na sessão).
**Recomendação:** mover para um repositório dedicado antes da F0.2. Só aí `CLAUDE.md`, `.claude/rules/` e o CI
(`.github/workflows/ci.yml`) funcionam plenamente como configuração da raiz do projeto.
