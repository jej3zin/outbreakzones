# Auditoria estática do legado — R1

Status: inventário completo; triagem arquitetural e inspeção estática seletiva concluídas. Auditoria funcional e homologação pendentes. Nenhuma migração, execução de código, instalação ou exclusão realizada.

## Evidências
- Commit preservado: `3f83883fbc424bc16f98b42fa56785f2411ebfff`; árvore original `2e9eb5d0cea139022b13a4c1aa01fd2d31e9d6f6`.
- 127 arquivos, 36 diretórios, 27.034.830 bytes de blobs (não tamanho comprimido do Git); 26 arquivos de testes TypeScript, incluindo 7 de benchmark. 12 WAV somam 25.344.936 bytes.
- Inventário completo por caminho em [LEGACY_INVENTORY.md](LEGACY_INVENTORY.md).
- O package.json declara Phaser ^3.87.0, TypeScript ~5.6.3, Vite ^5.4.11 e Vitest ^2.1.5; jogo 0.2.2. Cargo.toml declara Tauri 2 e launcher 0.1.2. Não são versões-alvo da nova geração.
- Leitura seletiva de arquitetura, arte, licenças, configurações, código de domínio, persistência, launcher, cenas, workflows, SVGs e metadados dos dois mapas. Testes existentes inventariados, não executados.

## Matriz de reaproveitamento
| Componente | Decisão R1 | Evidência / condição |
|---|---|---|
| Simulation.ts | Portar | Núcleo desacoplado de Phaser, timestep 1/60, pausa e seed; acoplado a missões, policiais e ondas. Manter comandos/eventos, redesenhar relógio, chunks e níveis de simulação. |
| GridMap, WorldConfig, WorldMapLoader, Pathfinder | Portar/avaliar | Conversões, grade, colisão Tiled e heap de navegação; dimensões antigas fixas, tile 32. Comparar A* próprio com Godot e testar acesso por andar e invalidação de rotas. |
| Civilian, PoliceOfficer, Infected, HumanTarget | Portar | Estados, escolta, medo, visão, combate e investigação. Substituir dependência de papéis RTS por entidades genéricas, objetivos e comunidade; testar percepção e custo por população. |
| CombatSystem | Portar | Linha de visão, munição, prioridade e eventos; adaptar combate direto, alcance, cobertura e saúde localizada. |
| BuildingSystem | Portar | Porta/janela/garagem com estados, saúde, reforço, barricada e fechadura, navegação por ator. Expandir para edifícios, propriedade, muros, portões e pisos. |
| BuildingMaintenanceSystem | Portar — prioridade alta | Fila por acesso, custo antecipado, duração, validação de estado, reembolso se falhar. Acrescentar trabalhadores, estoque real, cancelamento, manutenção autônoma e persistência transacional. |
| DeployableStructureSystem | Portar — prioridade alta | Barricada, posto de atirador, tendas, dano, desmontagem, capacidade e grade. Atualmente posto atira sem operador explícito e tenda de recursos gera sucata periodicamente; mudar para trabalho, suprimentos e estoque. Loop infectados × estruturas e ordenação de alvos devem ser medidos. |
| WaveSystem | Adaptar | Agendador de ondas para cenários/eventos; não usar como única fonte de hordas no mundo persistente. |
| MissionScene, BootScene, game/config | Recriar | Phaser; MissionScene tem 1.657 linhas e integra UI, mundo, salvamento e objetivos. Usar cenas/nós Godot, sinais e sistemas separados. |
| CampaignSave, MissionProgression, GamePersistence, SaveBackup | Adaptar conceitos | Contratos de campanha, validação e backups; localStorage e endpoint HTTP, limite 1 MiB, inadequados como formato único de mundo. Novo schema, chunks, migrações, recuperação e testes de falha. |
| Tauri main.rs, launcher.js, launcher.html | Adaptar seletivamente | Gestão de versões, SHA-256, staging, verificação de caminhos e limites ZIP. Launcher aponta ao upstream antigo e exige game.html; recriar execução nativa e UI React. |
| Rust save_recovery.rs | Candidato à adaptação | Validação de envelope, backups, restauração; depende do schema legado e limites. Não integrar diretamente ao novo save. |
| CI/CD | Recriar | Node/Vite/Phaser e release web ZIP; workflow antigo dispara por tags. Novos pipelines independentes, sem publicar legado. |
| Documentação e testes | Preservar como referência / portar | ADRs, cenários de testes e benchmarks úteis; novas definições homologadas prevalecem. |

## P0 — bloqueios para distribuição e integração
1. **Áudio:** Legacy/docs/ASSET_LICENSES.md registra que os 12 WAV foram gerados no plano gratuito ElevenLabs, sem autorização comercial registrada. Não copiar para OzAssets nem empacotar em release comercial. Substituir ou obter comprovação de licença aplicável, incluindo atribuição quando exigida. O registro não constitui parecer jurídico nem verificação externa dos termos atuais.
2. **Atualizações:** main.rs usa URLs fixas do upstream antigo; SHA-256 confere integridade, não prova autenticidade de manifesto. Novo canal oficial deve ter manifesto assinado, chave confiável, validação de versão, rollback, limites de download em streaming, testes de instalação interrompida. Não executar instalador antigo.
3. **Persistência:** endpoint local /__save aceita GET/POST; revisar autorização e isolamento se algum servidor local for mantido. Preferir IPC/processo nativo e arquivos versionados do jogo, com escrituras atômicas e recuperação. Verificar concorrência, limites e migração antes de integrar.
4. **Isolamento:** workflows, releases e deploy antigos permanecem fora da raiz nova. Antes do merge, revisar regras de proteção/checks obrigatórios e impedir empacotamento de Legacy/. Não disparar releases por tags antigas.

## Arte e mapas
- mission-01.tmj: 120 × 90 células, 32 px, ortogonal; Ground, Terrain, Structures, Fence, Collision, Entrances, Obstacles.
- sector-04.tmj: 100 × 70 células, 32 px, ortogonal; Ground, Terrain, Structures, Collision, Entrances, Obstacles, Buildings.
- Ambos referenciam mission-tiles.svg. Podem servir de protótipo de importação/colisão, não são mundo definitivo.
- characters.svg: 192 × 96; mission-tiles.svg: 128 × 160. Converter e revisar pixel art 64 × 64, ancoragem dos pés, Y-sort, oclusão, colisão e animações. Não confundir dimensão do atlas com dimensão individual dos sprites.
- Conferir procedência de ícones, wallpapers, mapas e sprites; corrigir caminhos desatualizados no registro de licenças. Não presumir cobertura MIT para todos os recursos.

## Lacunas em relação à nova geração
O código inspecionado modela um RTS tático com missões e três policiais, não comprova a experiência sandbox de personagem individual. Implementar e testar WASD em oito direções, relógio de 30 min por dia, eras, mundo por chunks, necessidades, profissões, comunidades autônomas, economia, veículos e persistência de longo prazo. Não declarar funcionalidade ausente definitivamente sem revisão integral; estes itens não foram demonstrados pela evidência R1.

## Ordem de migração proposta
1. Consolidar GDD/TDD/ADD e demais documentos; preparar CI isolado e registrar limites.
2. Foundation: Godot, personagem, câmera, colisão, profundidade; launcher independente.
3. Portar navegação, regras de simulação e testes de domínio em módulos pequenos; comparar casos com o comportamento antigo.
4. Portar edifícios, projetos de manutenção e estruturas quando chegarem as fases correspondentes do roadmap.
5. Portar IA e eventos, substituindo regras RTS quando incompatíveis; medir benchmarks de carga.
6. Migrar somente recursos artísticos aprovados e substituir áudio bloqueado.
7. Homologar saves, atualizações, build Linux/Windows e integração operacional NEXUS.

## Critérios de encerramento da auditoria
- Revisão integral dos fontes e testes; execução baseline em checkout isolado de legacy/original (npm ci, npm test, npm run lint, npm run build; Rust/Tauri somente com dependências locais autorizadas).
- Registrar resultado real, versões de ferramentas, erros e benchmarks, sem simular resultados.
- Para cada migração, registrar SHA, origem, destino, licença, adaptação e evidência de teste; manter Legacy imutável.
- Nenhuma remoção definitiva até autorização do proprietário.
