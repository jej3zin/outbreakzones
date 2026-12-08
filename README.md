# Outbreak Zones (OZ)

**Documentação de fundação — revisão 1.0 — 07/12/2026**  
Estado: visão conceitual homologada pelo proprietário; implementação ainda não verificada.  
Idioma de referência: português do Brasil.

Outbreak Zones é um jogo de sobrevivência, exploração, RPG e terror em um mundo pré e pós-apocalíptico zumbi. O jogador pode acompanhar o surgimento da infecção, o colapso da sociedade e a reconstrução de comunidades independentes. A apresentação é 2D com profundidade, em top-down 3/4 e pixel art de 64 × 64 pixels. O mundo é persistente e evolui independentemente do jogador.

## Componentes

- **OzGame:** jogo independente, desenvolvido com Godot e GDScript.
- **OzLauncher:** aplicativo desktop independente para instalar, atualizar, reparar e iniciar OzGame, desenvolvido com Tauri, Rust, React e TypeScript.
- **NEXUS:** agente externo de desenvolvimento e manutenção, operando ferramentas locais autorizadas. Não é requisito de execução de OzGame nem de OzLauncher.

Plataformas iniciais: Linux e Windows. Singleplayer offline primeiro; cooperação e servidores dedicados em evolução futura. Não há promessa de paridade multiplayer na V1.

## Documentação oficial

| Arquivo | Responsabilidade |
|---|---|
| [VISION.md](docs/VISION.md) | Identidade, princípios, público e limites |
| [GDD.md](docs/GDD.md) | Mecânicas, mundo, personagens, comunidades |
| [TDD.md](docs/TDD.md) | Arquitetura, interfaces e persistência |
| [ADD.md](docs/ADD.md) | Direção visual, áudio e interface |
| [ROADMAP.md](ROADMAP.md) | Fases e critérios de saída |
| [PROTOCOLS.md](docs/PROTOCOLS.md) | Processo de engenharia e homologação |
| [AGENTS.md](AGENTS.md) | Operação de NEXUS e outros agentes |
| [PERFORMANCE.md](docs/PERFORMANCE.md) | Metas, orçamentos e benchmarks |
| [TESTING.md](docs/TESTING.md) | Estratégia de testes e evidências |
| [SECURITY.md](docs/SECURITY.md) | Integridade, distribuição e proteção de dados |
| [DECISIONS.md](docs/DECISIONS.md) | Registro de decisões e pendências |

## Estado e início

As 21 categorias conceituais foram aprovadas pelo proprietário em 07/12/2026. Esta entrega consolida o planejamento, não comprova implementação. Não foram fornecidos os arquivos da versão antiga; nenhum repositório foi criado ou alterado por esta entrega.

Antes da primeira implementação: revisar este pacote, inventariar o projeto antigo se recuperado, fixar versões das ferramentas, criar repositório e CI, e validar o escopo da Foundation. Consultar [ROADMAP.md](ROADMAP.md) e [DECISIONS.md](docs/DECISIONS.md).

## Convenções normativas

- **APROVADO:** diretriz expressamente homologada pelo proprietário.
- **PROPOSTA TÉCNICA:** detalhamento derivado das diretrizes, sujeito a validação e, quando alterar escopo ou comportamento, aprovação.
- **PENDENTE:** decisão ainda não tomada; não preencher silenciosamente com uma regra definitiva.
- **META:** resultado esperado, ainda não medido.

Em caso de conflito, prevalecem a decisão explícita mais recente do proprietário e o registro de decisões. Mudanças devem ser documentadas. A entrega contém documentação, não código, binários ou licenças concedidas pelo proprietário.
