# Outbreak Zones (OZ)

**Documentação de fundação — revisão 1.0 — 07/12/2026**  
Estado (26/12/2026, candidata): Foundation, World, Outbreak, Survival e Shelter H01–H07b integradas à main; [Survival v0.4.0 DEV publicada](https://github.com/jej3zin/outbreakzones/releases/tag/v0.4.0). Shelter R7d integrada à main; Shelter 0.5.0 DEV reconciliada em preparação [H07c/H07d](docs/SHELTER_RC_0_5_0.md), ainda sem release. Consulte [estado atualizado](docs/PROJECT_STATUS.md).
Idioma de referência: português do Brasil.

Outbreak Zones é um jogo de sobrevivência, exploração, RPG e terror em um mundo pré e pós-apocalíptico zumbi. O jogador pode acompanhar o surgimento da infecção, o colapso da sociedade e a reconstrução de comunidades independentes. A apresentação é 2D com profundidade, em top-down 3/4 e pixel art de 64 × 64 pixels. O mundo é persistente e evolui independentemente do jogador.

## Componentes

- **OzGame:** jogo independente, desenvolvido com Godot e GDScript.
- **OzLauncher:** aplicativo desktop independente para iniciar OzGame; cinco modos de instalação manual DEV, diagnóstico sob demanda e reparo local exclusivo do Shelter DEV. Desenvolvido com Tauri, Rust, React e TypeScript.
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

As 21 categorias conceituais foram aprovadas em 07/12/2026. Foundation está implementada; o código anterior permanece em Legacy/. World, Outbreak e Survival são previews opt-in com slots independentes. Survival acrescenta inventário, recursos visíveis, necessidades, ferimentos, sono, exposição e save próprio. Shelter H01–H06 acrescenta construção, fortificação, bases, manutenção, energia, agricultura e água (save composto schema 16); benchmark nativo e CI pós-merge aprovados. O Launcher inclui Shelter DEV com [reparo local](docs/SHELTER_H07B_R3.md). O [plantio delegado](docs/SHELTER_COMMUNITY_C01.md) e o acompanhamento individual foram integrados pela #132. Os [grupos de sobreviventes](docs/SHELTER_C02.md) e a autonomia comunitária avançaram até [R7c](docs/SHELTER_C02C_R7C.md), com homologação física registrada nas respectivas PRs. A candidata inclui R7c, mas integração/publicação e novos aceites ainda dependem dos gates. Veja [auditoria Shelter H07](docs/SHELTER_RELEASE_0_5_0.md) e [histórico Survival 0.4.0](docs/SURVIVAL_RELEASE_0_4_0.md). Consulte [estado atualizado](docs/PROJECT_STATUS.md), [ROADMAP.md](ROADMAP.md) e [DECISIONS.md](docs/DECISIONS.md).

## Convenções normativas

- **APROVADO:** diretriz expressamente homologada pelo proprietário.
- **PROPOSTA TÉCNICA:** detalhamento derivado das diretrizes, sujeito a validação e, quando alterar escopo ou comportamento, aprovação.
- **PENDENTE:** decisão ainda não tomada; não preencher silenciosamente com uma regra definitiva.
- **META:** resultado esperado, ainda não medido.

Em caso de conflito, prevalecem a decisão explícita mais recente do proprietário e o registro de decisões. Mudanças devem ser documentadas. A documentação conceitual original não concede licenças nem equivale à homologação de código ou binários.
