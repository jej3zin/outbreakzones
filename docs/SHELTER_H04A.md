# Shelter H04a — checkpoint composto

Base H03c2 fcddc1b2dba035aa4e2a221f391a51f97d3f09d1 (PR #96), CI push 50065062935 e PR job 154345556370 success: 740 verificações Shelter, zero falhas.

Schema 5 em memória, distinto de Survival schema 4. Checkpoint composto reúne mundo schema 3 (relógio, atores, regiões, IA, jogador), necessidades, ferimentos, exposição, inventários e estruturas (tipo, HP e portão aberto/fechado). Captura exige identidade dos objetos do mesmo runtime e fronteira de decisões resolvidas. Restauração usa objetos novos, topologia Shelter confiável, valida cada seção e só retorna conjunto completo; anexação da geometria ocorre antes de retomar simulação. Recusa células fora da política, HP inválido, abertura em não-portão, colisão com atores e ocupação de recipientes. Permite ator dentro de portão aberto. Preserva calendário e cooldown sem replay de ações. Testes incluem restauração exata, corrupção, isolamento de objetos, saldo dos recursos e continuação de meia-noite.

Não é ainda save em disco: H04b adicionará codec binário delimitado, SHA-256, geração imutável e perfil independente, reutilizando o store existente. H04c integra cena e comandos F5/F9; nenhum save antigo é migrado automaticamente. Não equivale a proteção contra edição maliciosa do save local nem a prova histórica de origem dos materiais. CI H04a pendente; main/tag/release preservadas.
