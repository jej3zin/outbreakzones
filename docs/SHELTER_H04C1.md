# Shelter H04c1 — integração jogável

Base H04b 2e0a51d3a92b4c00e143d6786a163c7dc5c60b2a (PR #98), CI push 50066696310 e PR 50066706976 success: 823 verificações Shelter.

Modo DEV opt-in: `--oz-outbreak --oz-shelter`. Incompatível com flag Survival, benchmark ou fixtures de save legadas. Mundo/Outbreak/Survival continuam disponíveis sem alteração de schema. Cena usa topologia Shelter, geometria integrada e projeção física. G coleta dos três recipientes, 1/2/3/H mantêm comandos Survival. Cursor sobre célula térrea: 4 barricada, 5 muro, 6 portão, R reparo, T abrir/fechar. Comandos estruturais enfileirados até sincronização do ator no tick; rejeição durante pausa, morte, sono, alcance inválido, falta de materiais ou ocupação. Projeção atualizada após mudança de estado/andar; F5/F9 usam schema 5 no perfil user://shelter-play/v1. Restauração substitui mundo, simulação e site juntos. Sem migração de saves anteriores.

HUD textual DEV, sem menu de construção definitivo ou preview de célula. Teste headless de comando, colisão, F5/F9, rejeição de carga inválida e morte; smoke da flag. CI pendente; H04c2 valida interação nativa e desempenho, ajusta ergonomia/feedback. Ainda não homologado localmente, nem disponível na release 0.4.0. Main/tag/release preservadas.
