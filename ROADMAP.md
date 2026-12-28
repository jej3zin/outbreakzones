# ROADMAP — Plano de versões

Revisão 1.0 | 07/12/2026 | Sequência homologada; critérios de saída são detalhamento proposto. Sem prazos ou percentuais de código inventados.

## Regra de entrega

Cada fase percorre Planejamento → Implementação → Validação → Auditoria → Correção → Otimização → Homologação → Merge. Escopo de fase fechado por evidências. Priorizar um pequeno recorte vertical antes de expandir. Componentes possuem releases independentes; a tabela representa marcos integrados do produto. Multiplayer não é bloqueador da V1.

| Marco | OzGame | OzLauncher / infraestrutura | Critérios de saída propostos |
|---|---|---|---|
| 0.1.0 Foundation | Godot, arquitetura, personagem, câmera, movimento, colisões, profundidade | skeleton Tauri; iniciar jogo local; CI, versões fixadas | WASD 8 direções, diagonal normalizada, rebind, ordenação visual, export e smoke nas plataformas |
| 0.2.0 World | bairro inicial, tiles/chunks, interiores/andares, relógio, iluminação, clima básico, save inicial | instalação local e verificação de pacote | 30 min/24h, travessia de chunks, transições de andar, save/reload consistente |
| 0.3.0 Outbreak | infecção, NPCs civis mínimos, transição regional inicial, infectados, percepção, combate e hordas | diagnóstico de execução e logs | demonstrar normalidade → surto → sobrevivência; som/visão, perseguição, combate e morte verificáveis |
| 0.4.0 Survival | inventário, saúde, necessidades, equipamentos, crafting | configuração, backup de saves | itens sem duplicação, atributos interligados, ferimentos e receitas, recuperação após save |
| 0.5.0 Shelter | bases livres, construção, fortificação, manutenção, energia, agricultura; tarefas comunitárias básicas | verificação e reparo de instalação | construir/reparar com recursos reais, portões e muros persistentes, automação básica de NPCs |
| 0.6.0 Living World | NPCs, comunidades independentes, facções, eras, economia, eventos, logística e diplomacia | notícias, changelogs, gerenciamento de versões | comunidades distantes trabalham sem duplicação, sucessão, migração, comércio e mudança de era |
| 0.7.0 Expansion | veículos, regiões, conteúdo, expansão procedural, suporte de dados a mods | distribuição assinada, gerenciamento inicial de mods | condução, carga, transições regionais, compatibilidade de saves, mod declarativo e rollback testados |
| 0.8.0 Alpha | integração de sistemas, modos e balanceamento, conteúdo e localização | integração de releases, UX e testes ponta a ponta | loop completo, modos offline alvo, sem bloqueios críticos nos cenários essenciais |
| 0.9.0 Beta | auditoria, correções, otimização e homologação | instaladores, atualização e recuperação, auditoria de segurança | benchmarks em hardware real, regressões, migrações e testes de falha; sem bloqueadores |
| 1.0.0 Lançamento | experiência offline completa e estável no escopo homologado da V1 | release estável assinada e documentação de suporte | aceitação do proprietário, testes verdes, builds reproduzíveis/documentados, recuperação e instalação aprovadas |

## Dependências críticas

- Foundation antes de chunks e profundidade avançada; relógio e persistência antes de evolução longa do mundo.
- NPCs civis mínimos no recorte 0.3; autonomia aprofundada em 0.6. Não antecipar uma simulação de cidade inteira antes de validar o bairro.
- Inventário/reservas antes de construção automática, economia e logística.
- Navegação dinâmica e acesso antes de trabalhadores autônomos e barricadas complexas.
- Persistência, atualização e backups antes de distribuição pública.
- Multiplayer depois de especificação de autoridade, segurança, replicação e teste de carga; roadmap próprio após a V1, salvo decisão explícita.

## Backlog de Foundation (proposto)

| ID | Entrega | Aceitação |
|---|---|---|
| OZ-F01 | Inventário de código/arte antiga e licenças, se recuperados | relatório reaproveitar/refatorar/descartar, sem importar às cegas |
| OZ-F02 | Repositório, árvore, política de branches e CI | checkout limpo, documentação, checks obrigatórios |
| OZ-F03 | Fixar toolchain e validar export templates | manifesto, lockfiles, build Linux/Windows |
| OZ-F04 | Núcleo Godot, relógio e contratos iniciais | projeto abre, modo headless, teste de relógio |
| OZ-F05 | Entrada e personagem | WASD, 8 direções, diagonal, remapeamento, colisões |
| OZ-F06 | Câmera, sprite e profundidade | cenário de referência, zoom, Y-sort, pixel nítido |
| OZ-F07 | Skeleton OzLauncher e contrato de execução | iniciar/fechar jogo, erro claro quando ausente, sem dependência NEXUS |
| OZ-F08 | Testes, logs, benchmark e homologação | evidências anexadas ao commit, sem falhas bloqueadoras |

OZ-F01 não bloqueia criação limpa caso os arquivos antigos não sejam recuperados; não apagar originais. O backlog pode ser refinado sem alterar escopo homologado. Cada issue deve possuir responsável, dependências, critérios de aceitação, riscos, testes e status.

## Estado atual (19/12/2026)

A revisão conceitual de 07/12/2026 mantém-se homologada. Foundation, World e Outbreak estão integradas à main. Survival 0.4.0 DEV foi [publicada](https://github.com/jej3zin/outbreakzones/releases/tag/v0.4.0). Shelter H01–H06 foi integrado pela PR #119; benchmark Linux RTX 2050 3/3, CI pós-merge 5/5. A distribuição 0.5.0 não está liberada: H07a e H07b estão integrados (cinco modos, diagnóstico e reparo local de Shelter). A #132 integrou o [plantio delegado](docs/SHELTER_COMMUNITY_C01.md) e o acompanhamento individual. Restam a confirmação física do ciclo de plantio, os testes de [grupos](docs/SHELTER_C02.md), empacotamento e homologação da candidata. Consulte [auditoria Shelter e preparação H07](docs/SHELTER_RELEASE_0_5_0.md), [histórico Survival](docs/SURVIVAL_RELEASE_0_4_0.md) e [estado do projeto](docs/PROJECT_STATUS.md). Os critérios de saída acima não foram alterados.

## Atualização factual — candidata 21/12/2026

C02b e R7a–R7b integrados; R7c homologada fisicamente na PR #137 e incluída nesta candidata, sem presumir merge. H07c prepara metadados 0.5.0, distribuição portátil dos cinco modos e verificadores; H07d exige a CI completa, aceite físico do pacote final e benchmark RTX 2050. Consulte [a candidata 0.5.0](docs/SHELTER_RC_0_5_0.md). Não altera critérios de saída nem antecipa Living World.


**26/12/2026:** R7d (#140) integrada e homologada fisicamente; candidata #138 reconciliada com main sem Living World (#139). Os gates de pacote, CI, homologação física final e distribuição continuam obrigatórios.
## Living World 0.6.0 — desenvolvimento empilhado (21/12/2026)

A PR draft #139 originalmente sobre a candidata Shelter (#138) contém L01 e L02a–c: comunidades independentes, produção, manutenção e logística paga no mesmo chunk remoto, com uma só identidade, território, estoque e carga. Consulte [contrato, testes e limitações](docs/LIVING_WORLD_L01.md). L03a introduz [identidade, prática, medo/estresse, confiança, família inicial e sucessão](docs/LIVING_WORLD_L03.md); [L03b parcial](docs/LIVING_WORLD_L03B.md) introduz confiança direcionada e no jogador, aprendizado informal, idade e preferência de trabalho. Encerrar L03 (famílias dinâmicas, adesão/saída, políticas e demais critérios sociais) e auditorias L02 antes de L04/L05, que permanecem pendentes. Não constitui integração, distribuição nem aceite físico de nenhuma versão.

**27/12/2026:** Shelter 0.5.0 publicada. A [reconciliação L03b-R](docs/LIVING_WORLD_RECONCILIATION.md) do Living World com a versão final preserva R7d e elimina a colisão de schema 29; a nova geração de save é 33. CI oficial e homologação física seguem exigidas; L03c e etapas posteriores pendentes.

**27/12/2026 — L03c1:** [famílias escolhidas e adesão/saída voluntária](docs/LIVING_WORLD_L03C1.md) com confiança bilateral, contatos físicos, reserva e cooldown. Schema 34 mantém leitura dos anteriores e R7d. Fundadores/núcleos familiares continuam fixos neste incremento; sem migração geográfica. CI e homologação física ainda obrigatórias, assim como os critérios L03/L02 remanescentes e L04–L06.

**27/12/2026 — L03c2a:** [migração física de moradores/famílias para comunidades conhecidas](docs/LIVING_WORLD_L03C2.md): convite presencial, ida/retorno automático, aceitação conjunta por contato e reservas, schema 35 com leitura 29–34, teste de mobilidade integrada. Prospecção social de longo alcance, fundadores, migração offscreen, deliberação coletiva e diplomacia permanecem pendentes. CI e homologação física exigidos antes de integração.

**28/12/2026 — L03c2b1:** [descoberta social e relatos confiáveis](docs/LIVING_WORLD_L03C2B1.md): contato físico amostrado, procedência, transmissão limitada e schema 36; 300 verificações locais aprovadas. Prospecção social autônoma de longa distância permanece pendente (L03c2b2). CI e homologação física antes da integração.

**28/12/2026 — L03c2b2:** [expedições sociais autônomas](docs/LIVING_WORLD_L03C2B2.md): setores derivados da origem, deslocamento público real, observação e retorno, schema 37 e 316 testes locais aprovados. CI e homologação física pendentes; visitas dirigidas por relatos e exploração offscreen não implementadas.

**28/12/2026 — L03c2b3:** [visitas autônomas a partir de relatos](docs/LIVING_WORLD_L03C2B3.md): memória do ponto público observado, visita persistente sem acesso territorial ou convite automático, schema 38 e 337 verificações locais aprovadas. CI e homologação visual pendentes; exploração offscreen e relações intercomunitárias permanecem posteriores.
