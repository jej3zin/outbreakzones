# V1.1 Interface — candidato integrado R1

## Escopo e rastreabilidade

- Base main: 4768788bc4fd37267205273da5f04438f0de0305.
- OzLauncher (PR #141): 4516e81bbb08170e0ab00b6f892ab82e8f87b64d.
- OzGame (PRs #142–#152): eafd83590daaf78f1070cca1bd55e7e086d5aff4.
- Consolidar os dois históricos sem alterar a aparência já aprovada. DECISIONS conserva os dois adendos.
- HUD, menu principal, seleção de modo, mundo, personagem, pausa, configurações, inventário, mapa, diário, comunidade, conversa e grupo fazem parte do candidato. História permanece indisponível nesta prévia e a criação de personagem é exclusiva do Sandbox.
- Nenhuma versão, esquema de save, assinatura, regra de publicação ou lógica de simulação é alterada nesta consolidação.

## Contrato de inicialização

O Launcher continua apresentando os cinco slots já existentes; o slot padrão Foundation não é alterado. Selecionando Shelter DEV no Launcher com a revisão candidata instalada, Jogar abre o menu do jogo. O backend emite `-- --oz-outbreak --oz-shelter --oz-menu`. O jogo reconhece esse conjunto exato, além de `-- --oz-menu`. O comando legado `-- --oz-outbreak --oz-shelter` permanece válido para provas técnicas. Versões anteriores de Foundation ignoram o argumento extra e seguem a rota Shelter original (compatibilidade por inspeção do código; export antigo não executado nesta etapa). Combinações conflitantes com --oz-menu são recusadas. A prova Rust de export Shelter do mesmo candidato deve observar OZ_MAIN_MENU_READY, sem OZ_SHELTER_READY antes de iniciar a partida.

## Homologação

`GODOT_BIN=/caminho/godot bash scripts/accept_interface_candidate_linux.sh --play` executa a bateria cumulativa headless e abre o menu com os mesmos argumentos do Launcher, em perfil XDG separado. Conferir em 1080p: legibilidade, fullscreen, menu, Sandbox e cinco dificuldades, criação de personagem, HUD, pausa, configurações, inventário, mapa, diário, F6/E/F2 e alternância F1. Validar voltar ao menu, salvar e carregar. Não gravar no perfil pessoal.

Validação real adicional obrigatória: export nativo do mesmo SHA, compilação/testes Rust/TypeScript do Launcher e abertura gráfica do Launcher instalado com ícone do aplicativo, wallpaper, seleção Shelter, Jogar e encerramento; confirmar desempenho e ausência de regressões. Headless não homologa a aparência nem a pilha Tauri.

## Distribuição conjunta

A pipeline existente está vinculada à publicação v0.4.0/Survival; H07c (ver SHELTER_RELEASE_0_5_0.md) ainda exige adaptação coordenada de versão, pacotes, manifestos e prova de distribuição. Preservar publicação protegida e aprovação explícita. Depois de homologado, planejar pacote de release contendo artefatos OzGame e OzLauncher da mesma revisão, checksums e assinatura, com documentação de instalação. Não publicar ou criar tag nesta etapa. Nenhuma alteração em main é autorizada por esta PR; não integrar as PRs componentes separadamente sem rever a cadeia.

## Evidência local (26/12/2026)

Godot 4.8 stable headless em Linux, perfil isolado, snapshot dos scripts de jogo (conteúdos equivalentes, com normalização de novas linhas em parte dos arquivos e UIDs gerados localmente); árvore remota completa ainda depende dos checks de CI. Resultado da bateria: 476/476 verificações (6 de entrada, 270 de apresentação e 200 de tratamento/cena). Rust/Tauri, export nativo e gráficos não executados neste ambiente: toolchain Rust, templates de exportação e sessão gráfica indisponíveis.
