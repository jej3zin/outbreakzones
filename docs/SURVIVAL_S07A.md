# Survival S07a — composição e checkpoint de domínio (16/12/2026)

Base S06 1e2da7e41cb93e57d7ebc2d31420092014a44153: core CI PASS.

- Sessão agrega S01–S06 em um adaptador de domínio com um único avanço de clock por tick; comandos de coleta, depósito, consumo, bandagem, corrida, sono, exposição e registro de dano. Gates combinados; clima usa modelo World existente. Sinais de abrigo, umidade e ameaça vêm do futuro adaptador de cena. Não chamar junto do avanço do scheduler existente.
- Restore de recipientes valida todos os IDs, posições, andares e capacidades contra topologia selada confiável; inventários candidatos independentes antes de troca. Sem alteração parcial por falha tardia.
- Checkpoint composto schema 1 em memória, com snapshots de clock/registry como testemunhas de correspondência exata. Carregador externo prepara mundo e topologia confiável; restore constrói quatro domínios candidatos e troca apenas após todas as validações. Consumíveis permanecem debitados no checkpoint. Não regrava nem migra saves schema 3.
- Só checkpoints vivos, sincronizados, não pausados. Morte bloqueia novas gravações de Survival; preservar o último checkpoint vivo. Não implementa restauração independente de morte, replay, codec binário ou gravação em disco. Restore é operação confiável, jamais comando de UI.
- S07b ainda precisa integrar scene/scheduler sem clock duplo, inputs e HUD, sinais ambientais reais, detecção de ameaças, codec/store transacional com migração e testes nativos F5/F9. S07a não declara versão 0.4.0 pronta. CI obrigatório, sem merge ou publicação.
