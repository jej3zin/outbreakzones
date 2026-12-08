# TDD — Technical Design Document

Revisão 1.0 | 07/12/2026 | Stack homologada; interfaces e implementação abaixo são propostas técnicas a validar.

## 1. Stack e fronteiras

| Componente | Tecnologia | Responsabilidade |
|---|---|---|
| OzGame | Godot 4.x estável; GDScript | Cena, entrada, render, simulação e UI |
| Extensões | C++ / GDExtension | Somente gargalos comprovados por profiling |
| Render | Renderizadores Godot Vulkan e Compatibility/OpenGL; linguagem de shaders Godot (semelhante a GLSL) | Iluminação, efeitos e compatibilidade |
| Mapas | TileMapLayer, CharacterBody2D, NavigationServer2D | Camadas, física e navegação |
| Dados | Godot Resources, SQLite, arquivos binários por chunk | Definições e persistência |
| Testes | GUT e scripts headless | Testes de lógica e integração |
| Rede futura | ENet / multiplayer Godot | Transporte; arquitetura de autoridade a definir |
| OzLauncher | Tauri 2, Rust, React, TypeScript, Vite, SQLite | Instalação, atualização, reparação, versões e lançamento |
| Distribuição | HTTPS, SHA-256 e assinatura digital | Transporte, integridade e autenticidade |

Fixar versões estáveis exatas (Godot, export templates, GUT, plugins, Rust, Node, dependências JS) na Foundation, por lockfiles e manifesto. A integração SQLite do Godot requer addon ou GDExtension compatível; não assumir suporte nativo. Selecionar e testar licença, Linux/Windows, exportação e recuperação antes de depender dela. O renderizador Compatibility pode exigir alternativas visuais para efeitos específicos. Referências oficiais a consultar durante implementação: https://docs.godotengine.org/ ; https://v2.tauri.app/ ; https://www.sqlite.org/ .

## 2. Organização do monorepo

```text
Outbreak-Zones/
├── OzLauncher/            # Tauri, frontend e instalador
├── OzGame/                # projeto Godot independente
├── OzAssets/              # fontes de arte e áudio, manifestos de licença
├── OzTools/               # importadores, editores, pipelines
├── OzTests/               # cenários, integração, benchmarks
├── docs/                  # documentos de referência
├── scripts/               # build, validação, exportação
├── .github/               # CI/CD, templates
├── AGENTS.md
├── ROADMAP.md
├── CHANGELOG.md
└── README.md
```

As pastas de código são propostas para o repositório futuro, não artefatos já implementados. OzGame e OzLauncher terão builds, testes e versões independentes. Dependências comuns devem ser contratos de dados versionados, não importações cruzadas de runtime. NEXUS é externo. Usar Git LFS seletivamente para assets grandes, se infraestrutura e política de armazenamento permitirem.

## 3. Arquitetura de OzGame

```text
Entrada → comandos de jogo → validação → sistemas de domínio
                                            ↓
                         estado autoritativo local + eventos
                          ↓              ↓            ↓
                        render          HUD       persistência
```

| Módulo | Responsabilidade | Dependências permitidas (conceito) |
|---|---|---|
| Game Core | ciclo de sessão, relógio, pausa, configuração | interfaces de sistemas |
| World Engine | regiões, chunks, terrenos, edifícios, clima, eras | relógio, armazenamento |
| Entity Engine | IDs estáveis, personagens, NPCs, infectados, animais, veículos | componentes, mundo |
| Survival | atributos, saúde, infecção, necessidades | entidades, relógio |
| Combat | resolução, percepção, ruídos, ferimentos | entidades, mundo, saúde |
| Inventory/Crafting | itens, recipientes, receitas, reservas | entidades, catálogo |
| Community | membros, políticas, territórios, tarefas, diplomacia | entidades, inventário, mundo |
| Construction | projetos, estrutura, manutenção | mundo, inventário, tarefas |
| Economy/Production | trocas, produção, agricultura, logística | comunidades, inventário |
| Persistence | salvamento, migração, recuperação | contratos versionados |
| Presentation | cenas, sprites, áudio e UI | consultas e eventos, não mutação direta de domínio |

Composição por cenas e componentes; evitar autoloads excessivos e dependências circulares. Serviços compartilhados pequenos e explícitos. Eventos tipados ou schemas claros; comandos de mutação validados e testáveis. Sem exigir ECS completo antes de medições. Catálogos imutáveis com IDs estáveis, recursos de conteúdo separados do estado vivo.

## 4. Relógio e simulação

Relógio simulado central: 48 segundos de jogo por segundo real durante jogo normal (24h em 30min). Usar contador inteiro de ticks ou tempo inteiro acumulado e delta controlado; não depender de FPS. A pausa singleplayer deve congelar simulação conforme política a fixar. Proposta: passos de física a 60 Hz; decisões de IA escalonadas e sistemas econômicos em frequência menor. Frequências finais dependem de orçamento e testes. Persistir relógio, seed e eventos relevantes; não usar tempo de parede para alterar saves sem regra explícita.

Comandos incluem emissor, tipo, payload, tick e resultado; eventos de domínio possuem ID, tipo, tick e referências. Não tornar todo estado event-sourced por padrão: snapshots consistentes com eventos relevantes bastam. RNG isolado por subsistema para testes reproduzíveis; não prometer determinismo bit a bit entre plataformas sem evidência.

## 5. Mundo, profundidade e chunks

Modelo sugerido: coordenada mundial X/Y, andar inteiro Z, índice de região e chunk; conversão explícita entre mundo, tile, tela e navegação. Sprite-base 64×64 não obriga todo objeto nem toda colisão a ter essa dimensão. Pivô nos pés; Y-sort para entidades no mesmo andar; camadas explícitas para solo, objetos, cobertura, telhado e efeitos. Pontes, escadas, subsolos e andares usam transições válidas; colisão e navegação respeitam andar. Telhados ocultáveis sem remover colisões ou estados de objetos.

Chunks possuem ID/posição, seed ou referência de mapa, versão, deltas persistentes, referências de entidades e estado regional. Proposta inicial: experimentar 16×16 e 32×32 tiles por chunk, medir memória/streaming antes de fixar. Área ativa em torno do jogador com margem de prefetch; operações de I/O e preparação de dados fora da thread principal quando seguro; aplicar mudanças de cena na thread apropriada. Histerese de carregamento para impedir churn nas bordas.

Níveis de simulação: ativo (física e NPC detalhado), próximo (decisões reduzidas), distante (agregados de recursos, população, deslocamentos e tarefas). Promoção/rebaixamento conserva IDs, reservas, recursos, ferimentos, tempo e ownership; a simulação distante não pode simultaneamente executar a mesma entidade ativa. Migração de hordas e caravanas entre chunks tem origem/destino e identificadores únicos. Testar viagens de ida e volta, fronteiras e mudanças de andar.

## 6. IA e comunidades

Camadas: percepção → memória de fatos conhecidos → avaliação de necessidades/Utility AI → planejamento GOAP quando necessário → FSM de execução → resultado. Compartilhar cache de caminhos e limitar replanejamentos; invalidar navegação após portas, barricadas e mudanças estruturais. Estados mínimos de infectados: dormente, patrulha, investigação, perseguição, ataque, perda do alvo; transições dirigidas por percepção e condição.

NPCs e comunidades usam tarefas com ID, tipo, prioridade, requisitos, local, responsável opcional, reserva, progresso e estado. Resolver alocação, capacidade, cancelamento, concorrência e morte do trabalhador. Comunidades externas usam as mesmas regras econômicas e estruturais, inclusive quando simplificadas. Evitar LLM por NPC e acesso a serviços externos em runtime.

## 7. Contratos de dados sugeridos

| Registro | Campos mínimos propostos |
|---|---|
| World | world_id, schema_version, content_version, seed, game_tick |
| Region | region_id, era, service_state, threat, resource_summary |
| Chunk | chunk_id, x, y, floor, revision, base_ref, deltas |
| Entity | entity_id, archetype_id, position, floor, state, revision |
| Item | item_id, definition_id, quantity, condition, container_id |
| Container | container_id, owner_ref, capacity, inventory_revision |
| Community | community_id, leader_id, members, territory_ids, policies |
| Structure | structure_id, type, material, position, condition, owner_ref |
| Task | task_id, type, state, priority, assignee, requirements, progress |
| Reservation | reservation_id, task_id, item_id, amount, state |
| Vehicle | vehicle_id, condition, fuel, parts, cargo_container_id |

IDs não reciclados dentro do save; referências validadas; unidade de peso/volume e condição definida no schema. Migrações para IDs de conteúdo removido e itens de mods ausentes devem ser explícitas. O contrato final será versionado e acompanhado de testes de compatibilidade.

## 8. Salvamentos e recuperação

SQLite para metadados e relações; arquivos binários versionados para deltas densos por chunk. Não presumir atomicidade entre SQLite e filesystem: proposta de gerações imutáveis, arquivos temporários, checksum, manifesto de geração e ponteiro ativo publicado apenas após gravação consistente. Guardar geração anterior validada; ao reiniciar, usar última geração íntegra e oferecer recuperação sem sobrescrever o original. SQLite usa transações, integridade referencial e estratégia de backup compatível com WAL se ativado. Testar crash antes/depois de cada etapa, disco cheio, arquivos corrompidos, migração e rollback. Formato binário documentado, limite de tamanho e validação de entradas. Sem desserialização arbitrária de objetos executáveis.

Diretórios de saves separados por perfil/mundo e plataforma, fora da pasta de instalação. Alterar versão do jogo não apaga saves. Migrações em cópia, backup antes da transformação e aviso quando downgrade não for suportado. Versionar conteúdo, esquema e jogo separadamente.

## 9. OzLauncher

Camadas: frontend React → comandos Tauri estritamente permitidos → serviços Rust de instalação, verificação, versões, download e processos → filesystem/rede. Estados sugeridos: não instalado, verificando, baixando, instalando, pronto, executando, reparando, falha e recuperação. Interface exibe progresso e cancelamento quando seguro. Não executar comandos arbitrários fornecidos por conteúdo web.

Manifesto de release assinado inclui versão, plataforma, tamanho, hash, URI, compatibilidade mínima e identidade de assinatura. Atualizações vão para staging; verificar assinatura e hash antes de ativar. Troca de versão e rollback preservam a anterior quando viável. Impedir escrita fora do diretório permitido e travar atualização enquanto OzGame usa os arquivos. Singleplayer já instalado deve iniciar offline sem login obrigatório. Backup de saves, mods, notícias e changelogs previstos. OzGame também deve poder iniciar independentemente do launcher quando instalado corretamente.

## 10. Multiplayer e modding

Preparar comandos/estado com fronteira de autoridade; singleplayer usa autoridade local. Futuro multiplayer: servidor autoritativo, validação de comandos, replicação seletiva, sincronização de chunks e inventário, tratamento de latência e reconexão. ENet não resolve sozinho segurança, NAT, identidade ou anti-cheat. Não implementar promessa de multiplayer sem marco e testes dedicados.

Mods: começar com dados e assets declarativos, manifesto com versão/dependências/licença, validação de caminhos e compatibilidade; scripts executáveis somente com política de confiança explícita. Saves registram conjunto de mods; ausência exige diagnóstico e recuperação. API de modding definitiva pendente.

## 11. Critério de conclusão da arquitetura

Diagramas e contratos implementados em pequenos incrementos; testes de integração, export Linux/Windows, persistência consistente e profiling em hardware real. Mudanças de arquitetura exigem ADR em DECISIONS.md e revisão. Nunca declarar desempenho ou portabilidade só por escolher um framework.
