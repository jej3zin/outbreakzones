# TESTING — Validação e homologação

Revisão 1.0 | 07/12/2026 | Plano de testes proposto para as diretrizes homologadas. Todos os testes abaixo estão planejados, não executados.

## 1. Pirâmide de testes

Unitários: funções de domínio, relógio, atributos, cálculo de recursos, inventário, decisões e contratos. Integração: sistemas em conjunto, SQLite/chunks, navegação, eventos, instalação. Ponta a ponta: builds exportados, fluxo launcher → jogo, jornada de sobrevivência, saves e recuperação. Playtest: jogabilidade, legibilidade, dificuldade, arte, acessibilidade e experiência. Performance e segurança: cenários dedicados. Ferramentas propostas: GUT/Godot headless, Rust `cargo test`, testes frontend a selecionar, scripts CI e benchmarks locais.

## 2. Matriz de critérios essenciais

| ID | Cenário | Resultado esperado | Fase |
|---|---|---|---|
| T01 | WASD + diagonais + remapeamento | movimento em 8 direções; sem ganho diagonal | Foundation |
| T02 | Colisão, Y-sort, câmera e zoom | objetos bloqueiam corretamente; sprite não sobrepõe indevidamente | Foundation |
| T03 | Launcher inicia jogo local | estado correto, erro claro quando ausente; execução sem NEXUS | Foundation |
| T04 | 1.800s de jogo normal | avanço de 24h simuladas dentro da tolerância a definir | World |
| T05 | Chunk descarregado e recarregado | estado mantido; sem duplicar NPCs/itens | World |
| T06 | Escadas, telhados e subsolo | andar, visibilidade e colisão coerentes | World |
| T07 | Salvar, interromper gravação e restaurar | último estado íntegro recuperável | World+ |
| T08 | Civilização → surto → sobrevivência | mudança regional observável, sem travamento | Outbreak |
| T09 | Infectado percebe som, alvo oculto e obstáculo | comportamento conforme regras e alcance | Outbreak |
| T10 | Combate e ferimentos | resultado e morte coerentes; sem inputs duplicados | Outbreak |
| T11 | Fome, sede, sono, temperatura e recuperação | efeitos interligados, persistentes e legíveis | Survival |
| T12 | Transferência entre recipientes com limite | respeita peso/volume e acesso; sem duplicação | Survival |
| T13 | Crafting sem requisito / com requisito | falha explicada / consumo e resultado corretos | Survival |
| T14 | Projetar e construir muro/barricada/torre/portão | valida local, reserva material, executa e persiste | Shelter |
| T15 | Dois trabalhadores disputam recurso | só consumo permitido, fila coerente | Shelter |
| T16 | Portão deteriorado, manutenção automática | reparo com material; sem material, bloqueio visível | Shelter |
| T17 | Transferir base, abandonar e retornar | território e estruturas persistentes | Shelter |
| T18 | NPC morre durante tarefa | tarefa reatribuível, reserva resolvida | Living World |
| T19 | Comunidade distante trabalha e volta a ativa | conservação de recursos e IDs; sem simulação dupla | Living World |
| T20 | Líder morre, diplomacia ou migração | sucessão e relações consistentes | Living World |
| T21 | Regiões em eras diferentes | transição local, serviços/recursos coerentes | Living World |
| T22 | Veículo com combustível/carga/avaria | condução, estado e carga persistentes | Expansion |
| T23 | Mod incompatível ou ausente | diagnóstico e recuperação sem destruir save | Expansion |
| T24 | Atualização com assinatura/hash inválidos | rejeição sem alterar instalação válida | Expansion |
| T25 | Interrupção de atualização / disco cheio | restauração segura, dados do jogador preservados | Beta |
| T26 | Jogar offline sem NEXUS e sem internet | fluxo essencial disponível após instalação | Beta |
| T27 | PT-BR/EN, remapeamento e escala de HUD | conteúdo legível, sem comandos conflitantes | Alpha/Beta |
| T28 | Sessão longa e benchmark | sem vazamento ou regressão bloqueadora; metas avaliadas | Beta |
| T29 | Morte e novo personagem no mesmo mundo | regras do modo respeitadas, consequências preservadas | Alpha |
| T30 | R, mouse, Delete e Esc em modo construção | só ação contextual válida; sem disparo/destruição indevida | Shelter |

## 3. Invariantes de integração

Conservação de recursos; IDs únicos; estado de cada entidade em um único nível de simulação; progresso temporal independente de FPS; ocupação e colisão coerentes com andar; salvamento íntegro ou recuperação da geração anterior; cancelamento de tarefa libera reservas; rejeição de pacote adulterado. Propriedade e validação de limites em operações destrutivas.

## 4. CI, ambiente local e evidências

Pipeline sugerido: lint/import → unitários → integração → export/build Linux/Windows → smoke → relatório. Testes de UI nativa, GPU, áudio, input real e performance precisam ambiente apropriado. Registrar commit, comando, versão da ferramenta, SO, configuração, seed, exit code, duração, saída e artefatos. Marcar PASS/FAIL/SKIP/BLOCKED/NOT RUN; SKIP e NOT RUN não são PASS. Repetir após alteração de código, dependência, build ou migração relevante. Não usar captura isolada como substituto de teste funcional.

## 5. Aceite de release

Cobertura dos cenários essenciais, zero P0/P1 abertos, revisão de P2, performance medida, saves/migração/backup, instalação/atualização/rollback, segurança/licenças, playtest Linux/Windows e aceite registrado. A cobertura numérica de linhas não substitui cobertura de comportamento. Gates e limiares exatos a definir por fase. Nenhuma execução desta matriz foi realizada nesta documentação.
