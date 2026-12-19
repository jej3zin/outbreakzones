# Shelter H07a — Launcher e preview DEV independente

Base: merge da PR #119, `11a7bc04937aef4af3b558393433f9c43bbfebfe`.
Data: 19/12/2026. Escopo: modo de lançamento, integridade de preview e regressão de modos; sem alteração de gameplay, schema 16, saves, dependências, versões ou política de publicação. A PR documental #120 permanece independente desta implementação.

## Contrato

- Novo enum Shelter e seleção no frontend; backend usa somente o slot `versions/shelter-dev` e os argumentos fixos `-- --oz-outbreak --oz-shelter`. O jogo já valida essa combinação e usa `user://shelter-play/v1`. Não habilitar Survival junto com Shelter.
- Um processo de jogo por Launcher, guarda de sessão compartilhada, recuperação e confirmação de stop existentes. Não alterar Foundation, World, Outbreak ou Survival.
- O novo preview é derivado do mesmo export nativo Linux/Windows, antes da montagem do pacote legado. Tem os seis arquivos: executável, PCK, DEV-REVISION.txt, DEV-MODE.txt, LEIA-ME.txt, SHA256SUMS.txt. DEV-MODE.txt contém duas linhas exatas: `shelter-dev` e o SHA completo da revisão de build (LF). Inventário fechado, cinco hashes, sem arquivos extras, caminhos ou links simbólicos. A revisão em DEV-MODE deve coincidir com DEV-REVISION. O verificador Python exige também a revisão exata esperada pelo CI.
- Um pacote Survival com os cinco arquivos antigos não satisfaz o slot Shelter. O Launcher detecta ausência/inconsistência antes do spawn e não reserva marcador em caso de falha. O status de presença de arquivos não comprova integridade; a leitura de hashes ocorre somente no lançamento, não a cada 750 ms.
- A identidade local e SHA-256 não autenticam o publicador nem protegem de alteração simultânea por outro processo do mesmo usuário. Não se exige que um Launcher DEV aceite somente uma revisão de build própria, pois os componentes têm versões independentes; a aceitação de um run exato depende do download verificado. Nada substitui a assinatura de produção.
- Artefatos novos `OzGame-SHELTER-DEV-linux-x86_64-<sha>` e `OzGame-SHELTER-DEV-windows-x86_64-<sha>`; os nomes e cinco arquivos dos previews anteriores seguem intactos. O workflow exige os checksums/identidade da mesma revisão, smoke Linux gráfico e Windows headless, cinco modos iniciados e encerrados com marcadores exclusivos de Shelter/Survival via gerenciador real de processo nos dois hosts. A publicação continua bloqueada na versão existente; não criar tag nesta etapa.

## Validação disponível

Local (ambiente de desenvolvimento, Godot 4.8):
- 192/192 blobs Godot da cópia R4 conferidos contra a árvore de main antes do teste, incluindo assets.
- Cinco smokes de código-fonte headless com 120 intervalos e perfis XDG temporários; marcadores esperados, sem SCRIPT ERROR/ERROR, sem ativação indevida de Shelter/Survival. Não é export nativo, teste Rust ou GUI.
- 13/13 testes do script de staging/verify com arquivos fixture, incluindo Linux e Windows, revisão/mode incompatíveis mesmo com hashes válidos, corrupção, ausência, inventário extra/duplicado, link simbólico e destino já existente.
- 8/8 testes existentes de manifesto DEV do Launcher.
- YAML parseado e revisão de diff. Toolchain Rust e dependências frontend não disponíveis localmente; testes e compilação fixados em CI, ainda sem resultado nesta revisão. Os novos testes Rust cobrem slots, argumentos, verificação, pacote errado, corrupção, preservação de slots e guarda ativa/pendente; teste Unix de link simbólico.

## Homologação e limites

Requer CI integral no head exato, download do preview e Launcher do mesmo run, verificação dos artefatos e execução gráfica pelo proprietário Linux. Testar cinco seleções, início/fechamento, pacote ausente/adulterado com fixture isolada, bloqueio de troca em execução, F5/F9 Shelter e preservação dos quatro perfis anteriores. Não testar corrupção em instalação/saves reais. Windows tem testes nativos obrigatórios, mas GUI segue experimental.

H07b (reparo seguro), automação comunitária de NPCs, distribuição 0.5.0 e aceite de todos os sistemas Shelter permanecem pendentes. Sem assinatura, instalação automática, merge, tag ou publicação nesta candidata.
