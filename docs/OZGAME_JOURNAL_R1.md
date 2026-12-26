# OzGame — V1.1 Interface / Diário do Sobrevivente R1

Painel industrial nativo de três abas, disponível exclusivamente no Shelter DEV interativo. F3 abre/fecha fora do contexto comunitário (F3 na comunidade mantém autorização de coleta); Esc fecha. Sem alterações no cânone, no modo História, nas missões narrativas de Kohn ou nas dificuldades.

## Objetivos

Seis sugestões opcionais, recalculadas do estado real da partida ao abrir o diário: reserva de alimento (qualquer alimento consumível), água, bandagem, base ativa própria, pelo menos duas regiões conhecidas e grupo com pelo menos um acompanhante. Limiares provisórios de preparação (uma unidade ou duas regiões), não missões, recompensas, achievements, bloqueios ou progresso permanente. Consumir o último recurso ou abandonar a base faz a condição voltar a pendente. As sugestões não criam itens, NPCs, recursos ou eventos.

## Registro e anotações

- Registro automático de ações confirmadas pelo domínio existente: coleta, consumo/curativo, descanso, construção/reparo/reforço, base (criar/ocupar/abandonar/expandir), cultivar/regar/colher, recrutar/dispensar e salvar/carregar. Ações recusadas não entram. Não registra eventos globais ou informações invisíveis, nem pretende ser histórico completo de toda a simulação. Últimos 40 eventos, data/hora do calendário ficcional do jogo; eventos antigos são descartados.
- Até 20 anotações pessoais, 180 caracteres por nota, sem anexos, código ou markup interpretado. Adicionar e excluir explicitamente; nota vazia/longa e excedente recusadas. Não sobrescreve notas existentes.
- Dados em memória somente da sessão; reiniciar ou carregar checkpoint descarta notas e registros anteriores; uma carga bem-sucedida na sessão é registrada após o reset. A interface informa esse limite. Não cria arquivos adicionais, não altera schemas de checkpoint, não grava implicitamente e não confunde o diário de interface com o caderno canônico de Kohn.
- Pausa provisória do SceneTree enquanto aberto (como inventário/mapa). Prioridade de conversa, grupo, comunidade, sono, morte, operações pendentes e outros overlays mantida. Não disponível nos benchmarks/fixtures. Sem trabalho periódico extra do diário.

## Aceite

`GODOT_BIN=/caminho/godot bash scripts/accept_main_menu_linux.sh --play` (perfis XDG isolados). Iniciar Shelter DEV, F3, conferir objetivos, coletar G, abrir novamente, registrar nota, selecionar/excluir e confirmar registro das ações reais. Mapa/Tab/pause não devem empilhar com diário. F3 na comunidade continua seu comando original. A persistência, textos/objetivos da história e homologação visual em 1080p permanecem pendentes. Testes headless validam fatos, ações, limites, pausa e não escrita de save, mas não aparência física. Sem merge/release automático.
