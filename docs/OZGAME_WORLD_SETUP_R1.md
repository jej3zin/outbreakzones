# OzGame — Configuração do Mundo R1 (V1.1 Interface)

Conceito visual aprovado pelo proprietário em 26/12/2026 com cinco dificuldades obrigatórias: Fácil, Normal, Difícil, Pesadelo e Letal. Normal é padrão adotado para a prévia. Mantém Norberg/Shiba, canvas 1672×941, painel e cabeçalho aprovados. Wallpaper lossless sem rótulos/campos incorporados; controles nativos.

## Escopo da prévia funcional

- Sandbox, após seleção de modo: nome até 48 caracteres, semente manual 0–2147483647 ou aleatória, data relativa ao início do surto (14 dias antes ou início) ou data personalizada pelo calendário ficcional (13 meses de 28 dias e Dia de Ano), região inicial proposta entre Boa Vista, São João, Santa Helena, Monte Azul e Vila Aurora; cinco dificuldades exatas; propagação regional a partir do paciente zero como regra de design.
- Rascunho validado em memória, preservado ao voltar/avançar entre as telas. Sem conversão para calendário gregoriano ou definição nova da época do surto. O botão de semente sorteia um valor válido.
- Nenhuma das configurações de prévia altera ou grava no mundo fixo atual. Semente e spawn do Shelter DEV continuam fixos, data inicial e perfil sintético permanecem os existentes; não há simulação de paciente zero regional completa nem balanceamento dos cinco níveis. O aviso fica visível e Avançar exige confirmação explícita para testar o Shelter DEV com seus parâmetros reais. A criação de personagem ainda não foi implementada.
- Continuar/Carregar, HUD, F5/F9, schemas, CLI e versão preservados. Sem persistir rascunho em saves, sem sobrescrever dados, sem inventar multiplicadores. Futuro: ligar a configuração à geração de mundo e definir parâmetros de dificuldade, depois fluxo para personagem somente Sandbox. História continua bloqueada.

## Validação

Godot 4.8 local: 39/39 verificações de menu/rascunho/checkpoint. Conversão WebP lossless AE=0. CI e homologação gráfica pendentes, UI nativa pode variar em fonte e borda. `GODOT_BIN=/caminho/godot bash scripts/accept_main_menu_linux.sh --play` (perfil isolado). Conferir seleções, sorteio de semente, data personalizada, retorno e confirmação para jogo fixo. Sem merge automático.
