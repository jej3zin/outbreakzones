# Shelter H05b — persistência de bases

Base H05a c60c9c69df3d91cdaa969985b57c90e71b9812a6 (PR #102), CI push 50076893780 e PR 50076908851 success: 1102 verificações Shelter e benchmark gráfico aprovados.

Schema 6 compõe o checkpoint Schema 5 integral com território Schema 1 (IDs sequenciais, limites espaciais, reivindicações e base selecionada). O codec binário mantém magic Shelter e envelopa o payload anterior, com geração e digest SHA-256, tamanho delimitado e até 32 linhas de 20 bytes por base. O leitor aceita Schema 5 intacto; restauração cria registro vazio sem alterar estruturas, recursos ou personagens. Captura explícita posterior gera Schema 6; escritor não aceita Schema 5 como novo save. O store reutiliza o perfil de gerações imutáveis e trava de escritor; versões antigas recusam Schema 6 válido, sem downgrade. Recuperação pode retornar uma geração anterior Schema 5 se a nova estiver corrompida. Não autentica alteração deliberada do save.

Teste cobre duas bases, abandono com portão preservado, seleção, roundtrip, identidade de objetos, dados adulterados, leitura legada, append de nova geração, recuperação e recusa de downgrade. CI pendente.

A cena atual ainda usa Schema 5. Não ligar o novo store ao perfil jogável antes da integração conjunta de base registry, comandos, capture/restore e testes de cena (H05b2). H05c implementará manutenção condicionada a estoques e relógio. Não há migração automática nesta PR, nem alteração na main/tag/release.
