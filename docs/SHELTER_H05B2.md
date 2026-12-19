# Shelter H05b2 — integração jogável das bases

Base H05b 73544e5d8e60a94aceb9845e79a0b472031b1302 (PR #103), CI push 50077729729 e PR 50077746781 success: 1143 verificações Shelter e benchmark gráfico aprovado.

Cena Shelter passa a possuir BaseRegistry ligado ao registro de atores. B cria uma base na área local ou ocupa/reocupa uma existente; N abandona a base onde o jogador está. Comandos usam fila existente e posição autoritativa sincronizada no tick. Só no térreo, jogador vivo, acordado, sem pausa ou conflito de ação. A criação DEV usa quadra 4x4 alinhada à grade, dentro dos limites já validados, sem sobreposição. Não define uma base fixa no mundo. HUD informa base selecionada e situação do local; reivindicação não equivale a abrigo físico nem impede construção fora dela.

F5 grava Schema 6 no perfil Shelter existente. F9 restaura todos os domínios juntos e aceita Schema 5 com território inicialmente vazio. A migração não reescreve gerações anteriores: somente F5 posterior acrescenta uma geração nova. Saves de Outbreak/Survival não mudam. Teste de cena cobre migração, duas bases, abandono/reocupação, F5/F9 e rejeição atômica de território inválido, além da regressão de portões e colisões.

Limites: quadra 4x4 e teclas B/N são decisões provisórias de DEV; interface de delimitação personalizada, propriedade comunitária e manutenção por estoque ainda pendentes. H05c implementará manutenção com materiais conservados. CI desta PR pendente. Main/tag/release intactas.
