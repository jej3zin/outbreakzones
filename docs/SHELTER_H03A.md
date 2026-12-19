# Shelter H03a — durabilidade e reparos

Base H02b R2 7f18012d05c5327c73b33cd902ca3751d0fdf409 (PR #92); CI push 50060531470 e PR 50060544536 success; 538 + 29 + 22 = 589 checks Shelter sem falhas.

H03a adiciona HP por tipo (barricada 100, muro 200, portão 150), dano inteiro limitado, destruição sem devolução de materiais, desgaste determinístico de 2 HP/dia mediante comando confiável e reparo de até 25 HP por unidade de madeira/pedra/sucata respectivamente. Débito real e atômico na mochila, sem gasto em estrutura intacta, falta de recurso ou alvo inválido. Sessão alinhada e não pausada, jogador vivo e alcance estático exigidos para reparo. Valores DEV provisórios. Snapshot de tipos preservado para H02b e view destacada de durabilidade adicionada. Destruição remove tipo e HP juntos.

Ainda não há scheduler diário conectado, dano de NPCs, abertura de portões, bloqueio de navegação/percepção, integração de cena ou save. H03b tratará portões e obstáculos; scheduler deve contabilizar dias exatamente uma vez, inclusive ao restaurar, e H04 persistirá HP, recursos e construções em conjunto. Nunca expor dano ou desgaste como comandos livres do jogador. CI H03a pendente; sem merge, alteração de main, tag ou release.
