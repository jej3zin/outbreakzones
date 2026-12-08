# Foundation — backlog operacional R4

Derivado de ROADMAP.md, sem alterar os marcos homologados. Todos os itens abaixo estão abertos para execução, exceto o inventário preliminar e publicação documental já realizados. Não antecipar sistemas de versões posteriores apenas por existirem no legado.

| ID | Entrega / dependências | Aceitação e evidência |
|---|---|---|
| OZ-F01 | Baseline e auditoria remanescente do legado; checkout isolado. | Registrar versões, executar testes/lint/build quando autorizado, reproduzir RG01–RG06, revisar fontes restantes, triagem CVE/licenças. Não alterar Legacy. |
| OZ-F02 | Estrutura, governança, CI isolado; PR #1 e documentação. | Validar árvore, política de branches, proteção e checks; CI somente leitura, sem empacotar Legacy. Sem release. |
| OZ-F03 | Toolchain e export templates; após definição de ambiente e F02. | Manifesto com versões exatas, lockfiles, instalação aprovada, builds Linux e Windows comprovados. |
| OZ-F04 | OzGame mínimo; F02/F03. | Projeto Godot abre e executa headless; contratos de relógio e timestep, sem dependência Phaser; regressão RG09. |
| OZ-F05 | Entrada e personagem; F04. | WASD 8 direções, diagonal normalizada, controles homologados sem colisão de contextos, remapeamento e colisões. |
| OZ-F06 | Câmera, pixel art e profundidade; F04/F05. | Cena de referência top-down 3/4, sprites-base 64×64, filtragem nearest, Y-sort e oclusão, zoom. Assets com origem verificada. |
| OZ-F07 | OzLauncher mínimo; F02/F03 e contrato F04. | Tauri/Rust/React/TS; executar e acompanhar OzGame nativo, erro claro, encerrar processo corretamente; sem HTTP legado, sem atualização automática nesta fase. |
| OZ-F08 | QA e homologação; F01–F07 ou exceções documentadas. | Smoke Linux/Windows, logs, testes unitários, FPS e memória medidos, revisão, correções, aceite explícito antes do merge. |

## Rastreabilidade de achados e fases
- F01/F02: R1/R2/R3, inventário, baseline, isolamento e riscos de distribuição.
- F03/F07/F08: S03, S05–S10, S11 (contratos de launcher, plataforma, configuração, execução).
- F04/World 0.2: L06–L11, L13, RG06–RG11/RG13; relógio, chunks, topologia, persistência.
- Outbreak 0.3: L08/RG08, percepção, entidades e combate; perfilar população.
- Survival 0.4/Shelter 0.5: L01–L05, L12–L14/RG01–RG05/RG12–RG14; inventário, manutenção, estruturas, transações e tarefas.
- Living World 0.6: continuidade de comunidade, simulação distante, trabalhadores e logística.
- Expansion 0.7/Beta 0.9: S01–S04, S10–S12; distribuição assinada, instalação, rollback, verificação, testes negativos. Controles relevantes devem existir antes de qualquer distribuição pública, mesmo se a fase prevista for posterior.
- Assets: ASSET_MIGRATION_R3.md; nenhum WAV antigo migra automaticamente. Qualquer arte importada exige aprovação de proveniência, adequação visual e teste.

## Ordem de execução
F01 e F02 em paralelo quando independentes; F03 após infraestrutura; F04/F07 podem progredir em branches separadas após contratos; F05/F06 após núcleo; F08 transversal e gate final. Nenhum percentual de implementação inferido da quantidade de documentos.

As versões do Godot, Rust, Node e dependências não estão fixadas. A aceitação de cada tarefa exige os comandos, ambiente, commit, logs e resultado real. Não executar programas ou instaladores do legado na máquina do proprietário sem autorização apropriada.
