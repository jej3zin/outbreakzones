# S07b.2 — Gameplay Survival opt-in (16/12/2026)

Base S07b.1: CI em execução na consulta. Modo DEV ativado por --oz-survival junto da seleção Outbreak existente. Sem mudança do padrão Foundation/World/Outbreak ou dos perfis legados.

- Scheduler usa Survival.step_world como único avanço de relógio, depois executa ciclo existente de registry/AI/regiões, registra perda de HP real após ataques. Sangramento fatal encerra partida. Gate de corrida aplicado ao próximo tick do corpo; esquiva também bloqueada quando não pode correr, custo de esquiva provisoriamente igual a caminhada.
- G coleta uma unidade por item acessível nas fontes DEV, 1 comida, 2 água, 3 bandagem, H alterna sono/estado acordado. Sono exige abrigo e ausência de ameaça visível e sangramento; movimento/ataque/esquiva/escadas bloqueados durante sono. Acorda com ameaça ou ferimento. Sem salto temporal.
- Clima usa modelo existente, abrigo por interior/floor e chuva exterior; umidade é sinal transitório sem simulação de secagem ou roupas. HUD textual, sem novos assets ou menu definitivo.
- F5/F9 no perfil separado user://survival-play/v1 via codec schema 4; restauração staged do mundo, IA e Survival antes de alteração da cena. Sono transitório restaurado acordado. Morte não sobrescreve save anterior. Sem migração automática de legado.
- Teste headless de cena/controles/domínios/HUD/F5/F9/morte/clock e regressões do core. Ainda precisa CI PASS, validação nativa Linux, revisão de desempenho, UX, balanceamento e RC. Não publicar nem fazer merge.
