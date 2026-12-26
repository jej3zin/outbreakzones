# OzGame — V1.1 Interface / Configurações R1

Design industrial nativo compartilhado entre menu principal e pausa do Shelter DEV. Quatro abas em PT-BR. O menu de pausa permanece proprietário da pausa; edição de preferências não avança simulação nem altera checkpoints.

| Aba | Implementado | Limites |
|---|---|---|
| Vídeo | Tela cheia/janela; resolução de janela 1280×720, 1600×900, 1920×1080, 2560×1440 (limitada à área útil); 30/60/120 FPS ou sem limite; VSync; escala inteira no jogo | Tela cheia usa modo nativo; FPS limitado não é garantia de desempenho. CLI --windowed/-w tem precedência no início. Interface dos menus preserva escala fracionária. |
| Áudio | Volume geral via Master AudioServer; zero silencia | Sem conteúdo sonoro ou buses individuais integrados; música, efeitos, ambiente e voz desabilitados. |
| Controles | Mover (WASD ou setas), correr/agachar (Shift/Ctrl/Alt) via InputMap | Duplicatas rejeitadas; comandos DEV fixos fora do escopo. |
| Interface | Mostrar/ocultar HUD compacto; F1 preserva diagnóstico | PT-BR fixo, escala da interface e fonte aguardam layout responsivo. |

Padrões: tela cheia, resolução de janela 1280×720, 60 FPS, VSync ativo, escala inteira ativa, volume 100%, HUD visível, WASD/Shift/Ctrl. Voltar descarta o rascunho; Restaurar padrões apenas altera o rascunho. Aplicar valida tipos, opções e chaves, e grava preferências versionadas em `user://oz-settings-v1.cfg` com arquivo temporário e renomeação. Configuração ausente ou semanticamente inválida usa padrões; não altera saves. Alterações de vídeo necessitam confirmação em 15 segundos; cancelamento, timeout ou fechamento revertem as alterações. Falha ao persistir reverte runtime. Não depende de NEXUS, servidor ou launcher.

Aceite: `GODOT_BIN=/caminho/godot bash scripts/accept_main_menu_linux.sh --play` (perfis XDG isolados). Verificar graficamente cada aba a 1080p, janela/tela cheia, timeout de vídeo, navegação mouse/teclado, aplicar e reabrir. O teste headless verifica a política, controles, persistência, cancelamento e integração dos menus; não valida o compositor físico, áudio audível ou fidelidade visual. O perfil gráfico isolado não usa saves pessoais. Para conferir persistência entre lançamentos, reutilize os diretórios play-data/config/cache indicados no log. Não publicar nem integrar automaticamente.
