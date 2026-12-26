# DECISIONS — Registro oficial de decisões e pendências

Revisão 1.0 | 07/12/2026 | Fonte: definições e homologações explícitas do proprietário na conversa de planejamento de OZ. Registro consolidado nesta entrega, não transcrição literal.

## 1. Decisões homologadas

Todas as 21 categorias foram aprovadas em 07/12/2026: primeiro 20 categorias, depois Construções e comunidades. As especificações desta tabela têm precedência sobre propostas técnicas adicionais.

| ID | Categoria | Decisão | Referência |
|---|---|---|---|
| OZ-D01 | Identidade e pilares | OZ pré e pós-apocalíptico zumbi; liberdade, realismo, imersão, persistência, evolução e rejogabilidade | VISION |
| OZ-D02 | Direção artística | 2D com profundidade, top-down 3/4, pixel art 64×64, oito direções | ADD |
| OZ-D03 | Eras | Civilização, Infecção, Colapso, Sobrevivência e Reconstrução; transições regionais | GDD §2 |
| OZ-D04 | História/infecção | origem misteriosa, pistas, estágios de infecção; imunidade/tratamento/possível cura no mistério | GDD §3 |
| OZ-D05 | Mundo | aberto contínuo, híbrido, regiões, interiores, andares, persistência e chunks | GDD §4, TDD §5 |
| OZ-D06 | Tempo/clima | dia completo de 30 min, clima dinâmico e estações | GDD §4 |
| OZ-D07 | Personagens | personalização, profissões e progressão pela prática | GDD §5 |
| OZ-D08 | Sobrevivência | necessidades, saúde, ferimentos e condições interligadas | GDD §5 |
| OZ-D09 | NPCs | identidade, memória, necessidades, objetivos e sociedade autônoma; FSM/Utility AI/GOAP | GDD §6, TDD §6 |
| OZ-D10 | Infectados | recém-infectados, comuns, degradados, dormentes; hordas emergentes | GDD §3 |
| OZ-D11 | Combate | corpo a corpo, armas brancas/de fogo, furtividade, defesa e ferimentos | GDD §8 |
| OZ-D12 | Inventário | peso, volume, dimensões, condição, recipientes, crafting e equipamentos | GDD §9 |
| OZ-D13 | Economia | dinheiro/trabalho pré-surto, escambo/serviços pós-surto, reconstrução econômica | GDD §10 |
| OZ-D14 | Veículos | carros, motos, caminhões, embarcações e manutenção | GDD §10 |
| OZ-D15 | Modos | história, sandbox, sobrevivência, hardcore, criativo; multiplayer futuro | GDD §1 |
| OZ-D16 | Interface | HUD configurável, inventário, mapa opcional, diário, PT-BR/EN e controles remapeáveis | GDD §11–12 |
| OZ-D17 | Stack | Godot/GDScript/GDExtension quando necessário; Tauri/Rust/React/TS/Vite; persistência SQLite e chunks | TDD |
| OZ-D18 | Desempenho | metas 60 FPS FHD, 8 GB RAM e 2–4 GB VRAM; simulação por relevância | PERFORMANCE |
| OZ-D19 | Organização | monorepo; OzGame e OzLauncher separados, assets/tools/tests/docs/scripts | TDD §2 |
| OZ-D20 | Protocolos | desenvolvimento incremental, pipeline de validação, auditoria, homologação e merge; roadmap 0.1–1.0 | PROTOCOLS, ROADMAP |
| OZ-D21 | Construções | bases não fixas, múltiplas, barricadas, torres, muros, portões, melhorias, manutenção, comunidades autônomas, funções, políticas, filas, territórios e diplomacia | GDD §6–7, §11 |

Decisões transversais: nomes **OzLauncher** e **OzGame**; NEXUS auxilia o desenvolvimento com ferramentas locais, não é dependência de execução; Linux e Windows; singleplayer offline inicial; cooperativo futuro. Controles originais e de construção aprovados. Modding é objetivo aprovado. Projeto anterior em outro perfil falhou por falta de visão e planejamento; nenhum arquivo antigo foi disponibilizado nesta entrega.

## 2. Detalhamentos propostos, não automaticamente homologados

- OZ-P01: viewport 640×360, tamanho de tile inicial a testar, pivôs e convenções de exportação.
- OZ-P02: chunks candidatos 16×16/32×32 tiles, ticks de física/IA, contratos de IDs e reservas, geração consistente de saves.
- OZ-P03: schemas de dados, estado de tarefas e validação de concorrência.
- OZ-P04: manifesto assinado, layout de release, estratégias de rollback, política de modding declarativo.
- OZ-P05: critérios de saída por fase, backlog Foundation, CI, severidade de bugs e gates de benchmark.
- OZ-P06: instruções operacionais para NEXUS, divisão de funções e limites; dependem de autorização e capacidade real.
- OZ-P07: refinamentos de controle contextual, comportamento de pausa, UI/acessibilidade e resolução de conflitos.

Esses itens operacionalizam decisões aprovadas, mas não devem alterar mecânicas ou escopo sem validação. Valores candidatos não são parâmetros definitivos.

## 3. Pendências de refinamento

| ID | Pendente | Quando resolver |
|---|---|---|
| OZ-U01 | localizar arquivos antigos e verificar licenças | antes de reaproveitar; não bloqueia documentação limpa |
| OZ-U02 | versões exatas, integração SQLite/GUT, renderizadores, toolchain instalada | Foundation |
| OZ-U03 | tile, viewport/zoom, dimensão do bairro, geometria e chunk size | Foundation/World |
| OZ-U04 | geografia final, país, narrativa e causa fictícia da infecção | World/Outbreak |
| OZ-U05 | balanceamento, dificuldade, transmissão fictícia, tratamentos e imunidade | Outbreak/Survival |
| OZ-U06 | custos, materiais específicos, durabilidade, manutenção, políticas padrão e regras territoriais | Shelter/Living World |
| OZ-U07 | escala populacional e simulação, hardware/presets de benchmark | desde Foundation; refinar Living World |
| OZ-U08 | identidade visual final, paleta, logos, áudio e assets de referência | desde Foundation |
| OZ-U09 | formato final de saves/mods, migração, distribuição e chaves | World–Beta |
| OZ-U10 | monetização, licença do projeto, classificação etária e infraestrutura comercial | antes da distribuição pública |
| OZ-U11 | multiplayer, autoridade, identidade e rede | roadmap futuro próprio |

A aprovação conceitual foi de 21/21 categorias; não significa que 100% dos parâmetros, conteúdo, implementação ou testes estejam concluídos.

## 4. Modelo de ADR para mudança futura

```text
ADR-ID / data / responsável:
Status: proposto | aprovado | rejeitado | substituído
Contexto e decisão anterior:
Alternativas e evidências:
Decisão e justificativa:
Impacto em gameplay, arquitetura, saves, performance e segurança:
Migração e rollback:
Aprovação e referência:
```


## Calendário oficial — adendo de 08/12/2026
Aprovado pelo proprietário: meses de 28 dias, inclusão de Sol, 1 dia neutro e início do ano na primavera. Mantido ano de 365 dias: 13 × 28 + 1. Ordem oficial posterior: Abril, Maio, Junho, Sol, Julho, Agosto, Setembro, Outubro, Novembro, Dezembro, Janeiro, Fevereiro, Março. Dia de Ano (Dia Branco) após 28 de Março, fora do mês e da semana. Referência do proprietário: ocorre após 31 de dezembro gregoriano correspondente. Sem época ou regra de conversão definida; não inferir equivalência exata a 1 de janeiro. Limites sazonais de 91 dias são provisórios; ano começa na primavera. Substitui aproximação anterior de mês de 30 dias, sem alteração do relógio 48:1.

## OZ-D22 — Homologação por plataforma (14/12/2026)

Status: aprovado pelo proprietário. Linux é a plataforma prioritária, com homologação gráfica e funcional em hardware real. Windows continua suportado por builds x86_64 e testes automatizados nativos obrigatórios; sua distribuição deve ser identificada explicitamente como experimental até homologação gráfica. A indisponibilidade de Windows para teste manual não bloqueia o desenvolvimento ou a distribuição experimental, desde que os demais gates sejam satisfeitos. Não dispensar licenças, integridade, assinatura de produção, aceite de release e autorização de merge. A decisão não implica aprovação automática de publicação. Referência: PR #41, R17, comentário 7714774525.

## Registro complementar — OzLauncher (26/12/2026)

**APROVADO:** logo V1.0 de Shiba latindo para a esquerda, recorte parcial do corpo, moldura circular, pixel art PNG RGBA 64 × 64, sem a palavra Launcher. Escopo exclusivo do OzLauncher; ver [OZLAUNCHER_LOGO.md](OZLAUNCHER_LOGO.md). Integração técnica sujeita a checks e homologação física.


**APROVADO — OzLauncher interface R2 (26/12/2026):** tela inicial simples, wallpaper de entardecer aprovado, título central OUTBREAK ZONES, logo Shiba e botão Jogar vermelho. Sem navegação lateral nem textos removidos no mockup. Ferramentas existentes disponíveis pela engrenagem; estado local real em vez de versões de demonstração. Registro do ícone externo Linux sujeito a homologação. Referência: [OZLAUNCHER_LOGO.md](OZLAUNCHER_LOGO.md).


**HOMOLOGAÇÃO R2 / REFINAMENTO R3 (26/12/2026):** proprietário aprovou a interface em captura do próprio Linux e solicitou melhorar a qualidade do emblema e do wallpaper. Usar derivação de alta resolução da arte original para a UI e wallpaper sem perdas; preservar PNG oficial 64 × 64 do sistema, composição e operações. R3 posteriormente aprovada pelo proprietário em 26/12/2026; reconhecimento do ícone no GNOME não confirmado expressamente.

## OzLauncher — publicação conjunta (26/12/2026)

**APROVADO pelo proprietário:** incluir OzLauncher na mesma release que OzGame, inclusive na próxima candidata Shelter. Manter os quatro pacotes portáteis (OzGame e OzLauncher, Linux e Windows x86_64), produzidos a partir da mesma revisão validada e cobertos pelo mesmo inventário assinado. Windows permanece experimental conforme OZ-D22. Não republicar a v0.4.0 nem dispensar gates de CI, licenças e assinatura. A aprovação visual R3 não é autorização de publicação antecipada.

## Modos e criação de personagem — adendo de 26/12/2026 (OZ-D07 / OZ-D15)

Status: aprovado pelo proprietário. A criação de personagem é exclusiva do Sandbox. No modo História, por enquanto o jogador controla Kohn Norberg; não há criação de personagem nesse modo. A decisão não impede uma evolução narrativa posterior explicitamente aprovada. Não altera o catálogo de modos de OZ-D15 nem autoriza implementar os modos ainda ausentes. A seleção inicial usa o rótulo visual aprovado "Sobrevivência Livre" para a ponte de teste do Sandbox com Shelter DEV; não significa que todos os modos de sobrevivência independentes estejam implementados.

## Dificuldades do Sandbox — adendo de 26/12/2026 (OZ-D15)

Status: aprovado pelo proprietário. Cinco dificuldades em ordem crescente: **Fácil, Normal, Difícil, Pesadelo e Letal**. Normal é o padrão proposto para a interface, a confirmar se necessário. Configuração é um rascunho nesta etapa da V1.1 Interface; parâmetros de balanceamento, efeitos sobre NPCs/infectados/recursos e persistência são trabalho posterior. Não confundir seleção visual com alteração do mundo Shelter DEV.

## Editor visual de personagem — adendo de 26/12/2026 (OZ-D07 / OZ-D15)

Status: aprovado pelo proprietário. Exclusivo do Sandbox: nome, modelo corporal masculino ou feminino, tom de pele, estilo e cor do cabelo, vestuário inicial e visualização em quatro direções a partir de uma célula de 64×64 pixels. Kohn mantém a identidade fixa no modo História nesta etapa. O catálogo visual da prévia é provisório; não define atributos, profissões, vantagens, inventário ou mecânicas de gênero. Nenhum personagem canônico é substituído.
