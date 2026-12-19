# Shelter H04b — armazenamento em disco

Base H04a ffb18e0e0f15b46a7d43a910bffe00fbeaddfa13 (PR #97); CI push 50065688135 e PR 50065701046 success: 780 verificações Shelter.

Codec binário schema 5 com magic exclusivo, cabeçalho com geração, versão de topologia, tamanho do bloco legado e quantidade de estruturas. Bloco mundo schema 3, dez palavras de condições, 28 palavras de inventário (mochila + três recipientes, sete itens), linhas de 20 bytes por estrutura (x, y, tipo, HP, abertura). Térreo implícito, ordem canônica por célula, limite 512 estruturas, SHA-256 do envelope. Validação de comprimentos e tipos antes da restauração composta; sem desserialização de objetos. SHA-256 detecta corrupção, não autentica contra adulteração deliberada.

Perfil separado user://shelter-play/v1, reutiliza store de gerações imutáveis e bloqueio cooperativo de escritor. Arquivo temporário verificado antes de renomear; corrupção permite recuperação anterior, schema/topologia futura bloqueia fallback e gravação. Sem migração dos saves Survival/Outbreak. Testes isolados em diretório temporário, incluindo geração, digest, campos inválidos, concorrência, recuperação e continuidade. Limite existente de 128 gerações, sem exclusão automática; trava residual exige investigação antes de remoção. Não prometer durabilidade contra perda de energia em todos os sistemas de arquivos.

H04c deverá habilitar explicitamente a cena Shelter, comandos e F5/F9, restaurando projeção e runtime em conjunto. CI H04b pendente; sem alteração de main/tag/release.
