# Game Design Document — Empires of the Old World

| Campo | Valor |
|---|---|
| Versão | 0.2 — proposta para revisão (Etapa 1) |
| Estado | **Aguarda aprovação** — nada implementado |
| Género | Real-Time Strategy (RTS) histórico com construção de base |
| Plataforma | Windows PC (teclado + rato) |
| Modos | Campanha histórica · Batalha Livre vs IA |
| Motor / Linguagem | Godot 4.x · GDScript tipado |
| Estética | Pixel art 16-bit, perspetiva 2D isométrica (2:1) |
| Duração alvo de partida | 20–40 min (Batalha Livre) · 15–45 min (missão de campanha) |

Documentos relacionados: [TECHNICAL_ARCHITECTURE](TECHNICAL_ARCHITECTURE.md) · [GAME_BALANCE](GAME_BALANCE.md) ·
[ART_GUIDELINES](ART_GUIDELINES.md) · [HISTORICAL_REFERENCE](HISTORICAL_REFERENCE.md) · [ROADMAP](ROADMAP.md) ·
planos de sistema em [`systems/`](systems/).

---

## 1. Visão

> *Parte de um Centro Urbano e meia dúzia de aldeões. Domina a economia do teu território, atravessa quatro eras
> e conduz o teu império à hegemonia — na história ou contra rivais à tua altura.*

A referência de gameplay é *Age of Empires II*: economia de 4 recursos, construção de base, eras, árvore tecnológica,
counters e conquista. A referência é a **experiência**, não o conteúdo: nomes, números, interface, mapas, arte e
narrativa são originais (ver §16).

### 1.1 Pilares de design

| # | Pilar | Teste prático (uma funcionalidade só entra se passar em ≥1) |
|---|---|---|
| P1 | **Economia profunda mas legível** | O jogador consegue explicar de onde vem e para onde vai cada recurso? |
| P2 | **Decisões com custo de oportunidade** | Esta escolha tem um trade-off real (tempo, recursos, risco)? |
| P3 | **Identidade civilizacional** | Uma civilização joga de forma diferente por causa disto? |
| P4 | **Clareza retro** | O ecrã continua legível com 100+ unidades? |
| P5 | **Ritmo de sessão** | Mantém a partida dentro de 20–40 min sem fases mortas? |

### 1.2 Fora do âmbito da versão 1.0
Multiplayer, editor de mapas/cenários público, unidades navais e água navegável, diplomacia entre IA, elevação de terreno
com efeito em combate (decisão em aberto — §17), modding oficial (a arquitetura prepara-o, não é suportado).

---

## 2. Modos de jogo

### 2.1 Batalha Livre (Skirmish)

| Parâmetro | Opções v1.0 |
|---|---|
| Civilização | 4 civilizações + "Aleatória" |
| Adversários | 1 a 3 IA (2 a 4 jogadores no total), equipas fixas ou todos contra todos |
| Dificuldade da IA | Fácil · Normal · Difícil · Imperial (única com bónus económicos explícitos) |
| Mapa | Tipos de mapa procedimentais (§10) + tamanho (Pequeno 96² · Médio 128² · Grande 160²) + semente |
| Recursos iniciais | Baixos · Normais · Altos |
| Era inicial | Fundação · Expansão · Império |
| População máxima | 75 · 125 · 200 por jogador |
| Condições de vitória | Conquista · Maravilha · Pontuação com tempo-limite |
| Revelação do mapa | Normal (nevoeiro) · Explorado · Totalmente visível |

### 2.2 Campanha

- **Estrutura v1.0 (proposta):** 1 prólogo-tutorial (3 missões) + 1 campanha por civilização (4 missões cada) = **19 missões**.
  Ver [systems/CAMPAIGN.md](systems/CAMPAIGN.md) e [HISTORICAL_REFERENCE.md](HISTORICAL_REFERENCE.md) §6.
- Missões com **objetivos principais** (obrigatórios) e **secundários** (opcionais, dão recompensas de progressão).
- **Narrativa** contada por narrador + diálogos entre personagens em retratos pixel art, com ecrãs de introdução (ilustração estática + texto) e epílogo.
- **Personagens-herói:** unidades únicas com nome, retrato e regras próprias (ex.: morte do herói = derrota).
- **Progressão:** completar missões desbloqueia a seguinte, retratos/arte no Códex, e civilizações/mapas na Batalha Livre.
  Objetivos secundários desbloqueiam entradas do **Códex Histórico** (ver §15).
- Dificuldade escolhida por missão; registo de melhor resultado (tempo, objetivos secundários).

> **Estado (F1★h):** a estrutura de campanha está implementada, com o **capítulo I jogável** nas quatro campanhas (ver CAMPAIGN.md §8).
> - **Estrutura:** cada campanha tem 4 capítulos; os capítulos II–IV aparecem no mapa de campanha como "em preparação". O prólogo fica fora de âmbito.
> - **Missões:**
>   - *O Cerco de Niceia* — defesa e depois assalto;
>   - *Fuga de Stiklestad* — sobrevivência com herói;
>   - *A Perseguição dos Merkits* — raide contra relógio;
>   - *As Cinzas de Kaifeng* — escolta.
> - **Personagens-herói:** são unidades normais com etiqueta, nome e retrato. A regra "morte do herói = derrota" é um objetivo principal com falha `tag_destroyed`, não um tipo de unidade novo.
> - **Narrativa:**
>   - briefing com lugar, data, personagens e notas históricas;
>   - diálogos com retrato, que podem pausar a simulação;
>   - cartões de evento histórico durante a missão;
>   - epílogo no ecrã de resultado.
>   Cada texto de história indica se é **facto documentado**, **tradição ou lenda** ou **liberdade criativa**, com as fontes.
> - **Progressão:**
>   - a primeira missão de cada campanha está aberta;
>   - cada missão seguinte abre com a vitória na anterior;
>   - o perfil guarda o melhor resultado (dificuldade, tempo, secundários) e as tentativas;
>   - as vitórias desbloqueiam entradas do Códex.
> - **Ainda não implementado:**
>   - recompensas por objetivos secundários (por agora, só contam para o resultado);
>   - desbloqueios para a Batalha Livre. Por decisão de equidade, nunca serão uma vantagem numérica.

---

## 3. Loops de jogo

| Loop | Escala | Conteúdo |
|---|---|---|
| Micro | segundos | Selecionar → ordenar → observar → corrigir |
| Económico | 1–3 min | Recolher → depositar → investir (aldeões, edifícios, tecnologias) → recolher mais depressa |
| Estratégico | partida | Fundação → Expansão → Império → Hegemonia, com pressão militar contínua |
| Meta | campanha | Missão → recompensas → Códex/desbloqueios → missão seguinte |

---

## 4. Recursos e economia

| Recurso | Fontes | Usos principais |
|---|---|---|
| **Comida** | Arbustos de bagas, caça, rebanhos, fazendas, (pesca — fora de âmbito) | Aldeões, infantaria, cavalaria, eras |
| **Madeira** | Árvores | Edifícios, arqueiros, cerco, fazendas |
| **Pedra** | Jazidas de pedra | Muralhas, torres, castelos, Centros Urbanos |
| **Ouro** | Jazidas de ouro, Mercado (troca), relíquias de campanha | Unidades de elite, tecnologias, eras tardias |

Profundidade económica (P1) obtida por **decisões**, não por complexidade escondida:
1. **Distância de transporte** — construir depósitos perto dos recursos é a otimização principal.
2. **Esgotamento** — fontes acabam; ouro e pedra forçam expansão para território contestado.
3. **Fazendas renováveis com custo** — reconstrução manual ou fila automática (tecnologia).
4. **Mercado** (Era da Expansão) — compra/venda de recursos com preços dinâmicos (§4.1).
5. **Tecnologias económicas** — investimento com retorno diferido (decisão de payback).
6. **População** — Casas e Centros Urbanos limitam o crescimento.

### 4.1 Mercado
- Vender 100 de comida/madeira/pedra recebe ouro; comprar custa ouro. Cada transação move o preço ±3% (piso e teto definidos em GAME_BALANCE.md).
- Preços recuperam lentamente para o valor base. Taxa de transação de 30% (tecnologia reduz).
- Plano completo em [systems/ECONOMY.md](systems/ECONOMY.md).

---

## 5. Unidades

### 5.1 Classes e papéis

| Classe | Papel | Forte contra | Fraca contra |
|---|---|---|---|
| Aldeão | Economia, construção, reparação | — | Tudo |
| Infantaria de choque | Linha da frente, barata em ouro | Infantaria de haste, edifícios | Arqueiros, cavalaria pesada |
| Infantaria de haste | Anti-cavalaria | Cavalaria | Arqueiros, infantaria de choque |
| Arqueiros a pé | Dano à distância | Infantaria de haste | Cavalaria, escaramuçadores |
| Escaramuçadores | Anti-arqueiro barato | Arqueiros | Infantaria, cavalaria |
| Cavalaria ligeira | Mobilidade, raides, exploração | Arqueiros, aldeões, cerco | Lanceiros |
| Cavalaria pesada | Choque | Arqueiros, infantaria de choque | Lanceiros |
| Arqueiros montados | Assédio móvel | Infantaria lenta | Escaramuçadores, cavalaria pesada |
| Cerco | Edifícios / grupos | Edifícios, massas | Cavalaria, infantaria corpo-a-corpo |
| Heróis (campanha) | Narrativa, liderança | Varia | Varia |

### 5.2 Roster partilhado

| Unidade | Classe | Edifício | Era | Melhorias |
|---|---|---|---|---|
| Aldeão | Aldeão | Centro Urbano | I | — |
| Miliciano | Choque | Quartel | I | → Soldado de Linha (III) → Guarda Veterano (IV) |
| Lanceiro | Haste | Quartel | II | → Piqueiro (III) |
| Escaramuçador | Escaramuçador | Campo de Tiro | II | → Escaramuçador Veterano (III) |
| Arqueiro | Arqueiro | Campo de Tiro | II | → Besteiro (III) → Arbalestro (IV) |
| Batedor | Cav. ligeira | Estábulo | II | → Cavaleiro Ligeiro (III) |
| Cavaleiro | Cav. pesada | Estábulo | III | → Cavaleiro de Elite (IV) |
| Arqueiro Montado | Arq. montado | Campo de Tiro | III | → Arqueiro Montado Veterano (IV) |
| Aríete | Cerco | Oficina de Cerco | III | → Aríete Reforçado (IV) |
| Catapulta | Cerco (área) | Oficina de Cerco | III | → Onagro (IV) |
| Trabuco | Cerco longo alcance | Castelo | IV | — |
| Unidade única | ver §8 | Castelo | III | Elite (IV) |
| Unidade especial | ver §8 | Edifício único | II–III | — |

> **Estado (F10):** a linha do Arqueiro Montado (III, Campo de tiro) e a melhoria Veterano (IV) estão implementadas; os Chineses têm a
> lacuna do Veterano. As 4 unidades especiais de §8 existem (Toxotes, Escaldo, Estafeta do *yam*, Bomba trovão), treinadas também num
> edifício comum enquanto não há Castelo (CIVILIZATIONS §8, GAME_BALANCE §3.4). Trabuco e Castelo continuam no M4.

### 5.3 Formações (módulo dedicado)
Linha · Caixa · Dispersa · Coluna (marcha). Formações ordenam classes (corpo-a-corpo à frente, distância atrás, cerco na retaguarda),
sincronizam velocidade ao elemento mais lento e preservam a orientação no destino. Detalhe: [systems/NAVIGATION.md](systems/NAVIGATION.md) §7.

### 5.4 Posturas
Agressiva (padrão) · Defensiva (persegue até distância curta) · Manter Posição · Passiva.

---

## 6. Edifícios

| Edifício | Função | Era | Footprint (células) |
|---|---|---|---|
| Centro Urbano | Aldeões, depósito universal, eras, +5 pop, dispara flechas com guarnição | I | 4×4 |
| Casa | +5 população | I | 2×2 |
| Moinho | Depósito de comida, tecnologias agrícolas | I | 2×2 |
| Serração | Depósito de madeira, tecnologias de corte | I | 2×2 |
| Mina | Depósito de ouro/pedra, tecnologias de mineração | I | 2×2 |
| Fazenda | Fonte de comida renovável | I | 3×3 (não bloqueia) |
| Quartel | Infantaria | I | 3×3 |
| Paliçada / Portão de Madeira | Muralha barata | I | 1×1 por segmento |
| Campo de Tiro | Arqueiros, escaramuçadores | II | 3×3 |
| Estábulo | Cavalaria | II | 3×3 |
| Ferraria | Tecnologias de ataque/armadura | II | 3×3 |
| Mercado | Troca de recursos | II | 4×4 |
| Torre de Vigia | Defesa à distância, guarnição | II | 1×1 |
| Muralha de Pedra / Portão | Defesa | II | 1×1 por segmento |
| Universidade | Tecnologias de defesa/engenharia | III | 3×3 |
| Oficina de Cerco | Cerco | III | 4×4 |
| Castelo | Defesa pesada, unidade única, tecnologias únicas | III | 4×4 |
| Edifício único | ver §8 | II | varia |
| Maravilha | Condição de vitória | IV | 5×5 |

Regras: colocação apenas em terreno livre e **explorado**; construção por aldeões com rendimento decrescente por aldeão
adicional; HP do edifício cresce com o progresso; reparação custa recursos; cancelar construção devolve o investimento não gasto.

Arquitetura visual por civilização (4 conjuntos) — ver [ART_GUIDELINES.md](ART_GUIDELINES.md) §8.

---

## 7. Eras

| Era | Nome | Tema | Requisitos (indicativos) |
|---|---|---|---|
| I | **Era da Fundação** | Sobrevivência e economia base | — |
| II | **Era da Expansão** | Primeiro exército, controlo de território | Recursos + 2 edifícios da Era I |
| III | **Era do Império** | Poder militar, cerco, castelos | Recursos + 2 edifícios da Era II |
| IV | **Era da Hegemonia** | Unidades e tecnologias de topo, maravilhas | Recursos + 2 edifícios da Era III |

Avançar de era bloqueia a produção de aldeões no Centro Urbano que investiga (trade-off P2). **F6:** implementado (a era ocupa a
fila do Paço da Vila); requisito = tipos distintos de edifícios concluídos da era atual (Casa, Campo e Paço não contam); a Hegemonia
pede 1 edifício do Império enquanto só existir a Oficina de cerco (CIVILIZATIONS §3.1). Centro Urbano e Casas mudam de
aparência por era; os restantes edifícios têm um único visual (decisão de custo artístico).

> As eras são uma **abstração de jogo**, não períodos históricos (ver HISTORICAL_REFERENCE.md §1).

---

## 8. Civilizações

Modelo de assimetria: **roster partilhado + 3 bónus + 1 unidade única + 1 unidade especial + 1 edifício único
+ 2 tecnologias únicas + ≥2 lacunas na árvore tecnológica + arquitetura própria**. Tudo expresso em dados (`CivilizationDef`).

### 8.1 Império Bizantino — "A Muralha e o Ouro"
| | |
|---|---|
| Estilo | Defensivo-económico; resiste e vence com unidades caras e resistentes |
| Bónus | Aldeões mineram ouro +10% · Muralhas/torres/castelos +20% HP · Ferraria −15% custo |
| Unidade única | **Skutatos** — infantaria de grande escudo; armadura de projétil alta, lenta |
| Unidade especial | **Toxotes de Muralha** (Quartel de Guarda) — arqueiro que ganha +1 alcance junto a muralhas/torres |
| Edifício único | **Hipódromo** — estábulo que treina 20% mais rápido |
| Tecnologias únicas | *Fogo Grego* (torres causam dano de área a cerco) · *Tesouro Imperial* (tecnologias −15% ouro) |
| Lacunas | Sem Arbalestro; sem Cavaleiro Ligeiro |

### 8.2 Império Viking — "O Saque e o Machado"
| | |
|---|---|
| Estilo | Agressivo cedo; raides e infantaria rápida |
| Bónus | Aldeões cortam madeira +10% · Infantaria +10% velocidade · *Saque*: destruir edifícios devolve 10% do custo |
| Unidade única | **Ulfhednar** — infantaria de choque rápida; +25% ataque abaixo de 50% HP |
| Unidade especial | **Escaldo** (Salão Comunal) — apoio sem ataque; aura +1 ataque à infantaria próxima |
| Edifício único | **Salão Comunal** — +10 população, treina Milicianos |
| Tecnologias únicas | *Juramento de Sangue* (infantaria +15 HP) · *Expedições* (aldeões +10% velocidade) |
| Lacunas | Sem Cavaleiro de Elite; torres −20% HP; sem Onagro |

> Nota histórica: não existiu um "Império Viking" unificado — ver decisão em aberto D-07 (§17).

### 8.3 Império Mongol — "As Estepes em Movimento"
| | |
|---|---|
| Estilo | Mobilidade; arqueiros montados; atacar onde o inimigo não está |
| Bónus | Casas (*Ger*) −50% madeira · Cavalaria +10% velocidade · Edifícios militares constroem-se 25% mais depressa |
| Unidade única | **Cavaleiro das Estepes** — arqueiro montado rápido e frágil; dispara em movimento curto |
| Unidade especial | **Mensageiro do Yam** (Ordu) — batedor de visão alargada; aura +10% velocidade |
| Edifício único | **Ordu** — acampamento militar barato: treina cavalaria ligeira e serve de depósito de comida |
| Tecnologias únicas | *Arcos Compostos* (+1 alcance a montados) · *Engenheiros Conquistados* (cerco −20% custo) |
| Lacunas | Sem Guarda Veterano; muralhas sem última melhoria; fazendas −10% capacidade |

### 8.4 Império Chinês — "Engenho e Pólvora"
| | |
|---|---|
| Estilo | Economia sólida, defesa engenhosa, poder tardio com pólvora primitiva |
| Bónus | Centro Urbano treina aldeões 15% mais rápido · Fazendas +15% capacidade · Muralhas −25% pedra |
| Unidade única | **Alabardeiro Ji** — infantaria de haste com alcance 1,5; bónus anti-cavalaria |
| Unidade especial | **Bombarda Trovão** (Academia Imperial) — cerco que lança bombas de pólvora com dano em área |
| Edifício único | **Academia Imperial** — investigação 15% mais rápida |
| Tecnologias únicas | *Exame Imperial* (tecnologias económicas −20% tempo) · *Pólvora Refinada* (unidades de pólvora +20% dano) |
| Lacunas | Sem Cavaleiro de Elite; sem Arqueiro Montado Veterano |

Alvo de balanceamento: taxa de vitória por civilização entre 45% e 55% em simulações IA vs IA (GAME_BALANCE.md §8).

> **Estado (F6 / F1★e):** as quatro civilizações estão implementadas em dados, com adaptações de âmbito enquanto não existem muralhas,
> torres, castelos e pólvora — unidades especiais adiadas para o M4, bónus de fortificação por tag, Fogo Grego/Pólvora Refinada aplicados
> ao cerco, Alabardeiro Ji corpo a corpo, nomes de exibição revistos (Escutato, Salão do Jarl, Academia Hanlin, Hiperpiro, Exames keju,
> Fórmulas do Wujing). Tabela completa de diferenças em `docs/systems/CIVILIZATIONS.md` §8.

---

## 9. Combate

- Dois tipos de dano (**corpo-a-corpo**, **projétil**) e armaduras correspondentes; **bónus por classe** criam os counters.
- Ataques com tempo de impacto definido em dados (a animação sincroniza-se com a lógica, não o contrário).
- Projéteis simulados (tempo de voo, possibilidade de falhar alvos móveis); cerco com dano em área e fogo amigo.
- Aquisição automática de alvos segundo a postura; prioridades configuráveis por classe.
- Guarnição em Centro Urbano, torres e castelos (aumenta flechas disparadas).
- Sem moral, sem fadiga (cortado por P4/P5).

Plano completo: [systems/COMBAT.md](systems/COMBAT.md). Números: [GAME_BALANCE.md](GAME_BALANCE.md) §3–4.

---

## 10. Mapas

| Tipo de mapa | Descrição | Civ. favorecida (intencional, ligeira) |
|---|---|---|
| Planícies do Danúbio | Aberto, florestas dispersas | Mongóis |
| Fiordes | Corredores entre florestas densas e lagos (água não navegável) | Vikings |
| Vale do Rio Amarelo | Rio com vaus; recursos agrícolas ricos | Chineses |
| Colinas da Anatólia | Chokepoints rochosos, ouro escasso | Bizantinos |
| Arena | Bases cercadas por floresta (jogo económico) | — |

Gerador procedimental com semente reprodutível, simetria/equidade validada por testes (distância a recursos por jogador).
Mapas de campanha desenhados à mão. Tamanhos configuráveis (96² a 160² células na v1.0; arquitetura testada até 256²).

> **Estado (F10):** os 5 tipos são dados (`data/maps/templates/*.tres`, ADR-069) escolhidos na configuração da Batalha Livre, com a
> descrição e a civilização favorecida. A equidade é **exata** a dois jogadores: terreno, recursos e posição inicial são simétricos em torno
> do centro, e o teste `test_map_fairness` verifica 5 tipos × 3 tamanhos × 2 sementes (Paços espelhados, ligação por terra, distâncias e
> contagens de ouro/árvores iguais). Rio Amarelo: rio com 3 vaus e terra aberta fértil (sem bónus agrícola — T-46). Continental e Plano
> continuam disponíveis.

**Nevoeiro de guerra:** não explorado (preto) · explorado (terreno e edifícios conhecidos, sem unidades) · visível.

---

## 11. Inteligência artificial (visão de design)

| Dificuldade | Comportamento observável |
|---|---|
| Fácil | Economia lenta, ataques pequenos e tardios, não usa counters |
| Normal | Economia eficiente, avança de era a tempos razoáveis, responde a counters básicos |
| Difícil | Build orders otimizadas, ataques multi-frente, micro básico (retirar feridos, focar arqueiros) |
| Imperial | Difícil + bónus económico +20% (declarado ao jogador) |

Regras: a IA usa **as mesmas ordens** que o jogador, **não vê através do nevoeiro** (exceto Imperial, declarado) e é parametrizada
por dados. Plano técnico: [systems/AI.md](systems/AI.md).

**Estado (F1★f):** Fácil, Normal e Difícil implementados **sem qualquer vantagem** (a dificuldade muda reação, ações por minuto,
planeamento, eficiência da recolha, calendário militar, counters e micro — AI.md §6). A IA passa por seis estados estratégicos
observáveis no HUD: Desenvolvimento, Expansão (de era), Defesa, Preparação militar, Ataque e Recuperação. Imperial fica para o M4,
se ainda fizer sentido face à regra "sem vantagens injustas" do brief da Fase 7. A partida termina por eliminação (§12, regra mínima).

---

## 12. Condições de vitória e derrota

| Modo | Regra |
|---|---|
| **Conquista** (padrão) | Eliminado quando não tem unidades nem edifícios relevantes (exclui muralhas, fazendas, fundações não iniciadas) |
| **Maravilha** | Construir uma Maravilha e mantê-la durante 10 min de jogo |
| **Pontuação** | Maior pontuação ao fim do tempo-limite (economia + militar + tecnologia + exploração) |
| Campanha | Definidas por missão (objetivos, herói, tempo, sobrevivência) |
| Rendição | Sempre disponível |

Ecrã final com estatísticas (recursos recolhidos por minuto, unidades perdidas/mortas, tempo por era, aldeões inativos) —
também usadas na telemetria local de balanceamento.

---

## 13. Interface e controlos

Princípio: **apresentação retro, interface moderna** — tooltips com custos e efeitos, filas visíveis, feedback imediato,
atalhos consistentes, escala de UI configurável.

```
┌──────────────────────────────────────────────────────────────────────────┐
│ 🍎200 🪵200 🪨150 🪙100 👤3/5      [emblema] Era: Fundação [⌘ árvore]   ⧗ 08:14 [☰] │
│                         (mensagem de recusa, abana)                      │
│                      ┌ faixa "Uma nova era · Expansão" ┐                 │
│                                                                          │
│                         MUNDO ISOMÉTRICO  (+10 flutuantes nas entregas)  │
│ [notificações com ícone, desvanecem]                                     │
│ [aldeões inativos ×N]                                                    │
├──────────────┬────────────────────────────────────────┬──────────────────┤
│ Minimapa     │ Retrato ×2 · nome · PV · chips de      │ [fila de produção]│
│ (losango iso,│ atributos · estado  /  grupo: 16       │ Grelha 5×3 com    │
│ câmara, pings│ retratos com PV (clique foca)          │ atalhos Q…B       │
└──────────────┴────────────────────────────────────────┴──────────────────┘
```
**Estado F8 (F1★g):** HUD final implementado (`MatchHud`, ADR-058) — esquema acima. A grelha mostra ordens de aldeão
(Construir, Recolher, Mover, Recuar, Atacar, Parar), ordens militares, a página de construção (retrato + emblema do edifício na
arquitetura do jogador, Voltar em B), treino e investigação (custo efetivo, tempo, motivo quando desativada) e a fila com progresso;
um slot desativado explica-se ao clique ou atalho. Tooltips em cartão de pergaminho (nome, custo com ícones, descrição, motivo,
atalho). Feedback: textos flutuantes no mundo (entregas, unidade treinada, edifício concluído, tecnologia), números de recursos a
piscar (verde/vermelho), população a abanar quando cheia, faixa de nova era, alertas "Estamos a ser atacados!" com ping no minimapa,
transições curtas dos ecrãs. Menu principal, configuração de batalha (cartões de civilização com ficha), pausa, opções e ecrã final
com estatísticas e gráfico de população. Minimapa ainda sem nevoeiro (T-35).

| Ação | Controlo |
|---|---|
| Selecionar / caixa | Clique esquerdo / arrastar |
| Adicionar à seleção | Shift + clique/caixa |
| Todos do mesmo tipo no ecrã | Duplo clique ou Ctrl + clique |
| Ordem contextual | Clique direito (Shift enfileira) |
| Ataque-movimento | A + clique direito |
| Formação | Teclas F1–F4 (com grupo selecionado) |
| Câmara | Bordas, WASD/setas, botão do meio; roda = zoom em níveis inteiros |
| Grupos de controlo | Ctrl+1–9 atribuir · 1–9 selecionar · duplo toque centra câmara |
| Aldeão inativo / exército inativo | `.` / `,` |
| Grelha de comandos | Q W E R T / A S D F G / Z X C V B (fixa na F8; remapeável na v1.0 — T-37) |
| Minimapa | Clique ou arrastar move a câmara |
| Aldeão inativo (F8) | Botão acima do minimapa (seleciona o seguinte) |
| Ferramentas de debug (F8) | F10 (painel Mundo, inspeção de células, exércitos de teste, vitória/derrota forçadas) |
| Pausa / velocidade | Pause / +  − (0.5×–2×, só single-player) |
| Gravação rápida / carregamento | F5 / F9 |

Acessibilidade v1.0: cores de equipa com paleta segura para daltonismo + ícone de forma, escala de UI 100–200%,
legendas em todos os diálogos, atalhos remapeáveis.

---

## 14. Gravação e progressão
- Gravação manual, rápida (F5) e automática (a cada 5 min e no início de cada missão); 10 slots + autosaves rotativos.
- Gravações versionadas e com migração entre versões do jogo (ver TECHNICAL_ARCHITECTURE.md §11).
- Perfil de jogador separado das gravações: progresso de campanha, desbloqueios, Códex, estatísticas, opções.

> **Estado (F1★h):**
> - O perfil de campanha (`user://profiles/<id>/profile.json`) está implementado:
>   - versionado;
>   - escrito de forma atómica;
>   - com *checksum*;
>   - um perfil corrompido é posto de lado.
> - O estado da missão (triggers, temporizadores, variáveis, objetivos) faz parte do estado gravável da partida, com teste de *round-trip*.
> - A gravação manual, rápida e automática continua por fazer.

> **Estado (F10):** gravação completa da partida (TECHNICAL_ARCHITECTURE §11, ADR-066/067):
> - 10 *slots* manuais com nome, gravação rápida (F5 grava, F9 carrega) e 3 automáticas em rotação, a cada 5 min (Opções: 0–30; 0 = desligada) e no início de cada missão;
> - metadados por *slot*: data e hora, civilizações, mapa ou missão, modo, dificuldade, tempo jogado;
> - estado completo: mundo (combates, projéteis, construções e filas em curso, unidades em movimento com o caminho), IA, missão, câmara e grupos — a partida carregada continua com *hash* idêntico;
> - versionamento (ficheiro e mundo), SHA-256, escrita atómica, `.bak`, ficheiros danificados postos de parte e recuperação da cópia anterior;
> - ecrã Gravar/Carregar no menu de pausa e Carregar no menu principal; gravação recusada durante um diálogo que pausa a missão.

---

## 15. Códex Histórico
Enciclopédia in-game com entradas sobre civilizações, unidades, edifícios, personagens e eventos.
Entradas base disponíveis desde o início; entradas extra desbloqueadas por objetivos secundários de campanha.
Conteúdo derivado de [HISTORICAL_REFERENCE.md](HISTORICAL_REFERENCE.md); revisão factual obrigatória antes da publicação.

> **Estado (F1★h):**
> - O Códex abre a partir do ecrã de campanhas.
> - Tem 8 entradas, duas por civilização: o protagonista e o acontecimento do capítulo I.
> - As entradas são desbloqueadas pela vitória na missão. Cada uma tem um selo de estatuto e as fontes.
> - Ainda não existem entradas base nem entradas desbloqueadas por objetivos secundários.

---

## 16. Originalidade e propriedade intelectual
1. Nenhum asset, excerto de código, mapa, interface, texto ou música de jogos comerciais — nem traçado sobre capturas.
2. Nomes de unidades/tecnologias: termos históricos ou descritivos; evitar criações de outros jogos.
3. Bónus e estatísticas definidos a partir dos nossos KPIs; não replicar conjuntos de bónus de outros jogos.
4. Convenções de género (barra de recursos, grelha de comandos, minimapa) são aceitáveis; layout, molduras, ícones e estilo são originais.
5. Assets de terceiros apenas com licença compatível (CC0, CC-BY, OFL), registados em `CREDITS.md`.
6. Checklist de originalidade obrigatória em cada fase de conteúdo (ver `.claude/rules/ip-originality.md`).
7. Verificar marca "Empires of the Old World" antes de qualquer publicação comercial (decisão D-10).

---

## 17. Decisões de design em aberto

| ID | Questão | Proposta | Impacto se adiada |
|---|---|---|---|
| D-01 | Número de missões da v1.0 | 19 (3 tutorial + 4×4) | Alto em produção artística/narrativa |
| D-02 | Elevação de terreno com efeito em combate | **Não** na v1.0 (custo iso/pathing/arte elevado) | Médio |
| D-03 | Velocidade de jogo e pausa com ordens | Sim (single-player) | Baixo |
| D-04 | Caça e rebanhos (animais) no MVP | Não no MVP; sim no Vertical Slice | Baixo |
| D-05 | Heróis fora da campanha | Não | Baixo |
| D-06 | Número máximo de jogadores | 4 | Médio (performance/IA) |
| D-07 | Nome "Império Viking" vs "Reinos Nórdicos" | Manter "Império Viking" no jogo, contextualizar no Códex | Baixo |
| D-08 | Línguas na v1.0 | PT-PT + EN (chaves de tradução desde o início) | Médio se adiado |
| D-09 | Vozes (unidades/narração) | Sons de confirmação sem fala inteligível; narração em texto | Médio (custo áudio) |
| D-10 | Nome definitivo do jogo | Validar marca antes do Beta | Baixo agora |
