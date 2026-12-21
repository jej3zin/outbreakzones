# C02c R2 — Persistência de necessidades e rações comunitárias (DEV)

Continuação da PR #135 / issue #134. Não integra automaticamente a branch principal.

## Formato de checkpoint

- Shelter grava schema 20 com o estado anterior integral (16–19), mais medidores individuais, intenção anterior, tick de amostragem (int64), posição, piso e presença na região ativa da última amostra.
- Leitura dos schemas legados continua delegada aos codecs anteriores; a primeira carga inicializa necessidades como satisfeitas, sem inventar histórico. Não modifica gerações já gravadas.
- A codificação usa campos explícitos, tamanho limitado, contagem máxima de 256 atores e digest SHA-256. Valida a correspondência com os sobreviventes reais, ordem dos IDs, limites, intenção, coordenada, tipo dos campos e tempo antes de substituir o mundo. NPC recém-criado entre duas amostras tem marcador canônico; mortos e transformados não são gravados.
- Um leitor antigo não deve abrir schema 20. Rollback: usar a última geração anterior ao schema 20 ou backup, sem excluir gerações recentes; manter a branch isolada até aprovação.

## Consumo comunitário

- Somente NPC vivo, ativo, vinculado por F8, em rotina e fisicamente dentro da própria base reivindicada. Não exige presença do jogador; não acessa mochila ou fontes de outra base.
- A cada ciclo de IA (seis ticks), o trabalhador elegível pode consumir no máximo uma unidade real quando fome ou sede chega a 90%. Maior necessidade primeiro (água no empate); alimento perecível de vencimento mais próximo, depois alimento conservado comum. Usa a mesma redução de medidores do jogador e as transações de inventário existentes, sem duplicação nem crédito gratuito.
- Não interrompe ordens de plantio nem companheiros do grupo nesta etapa. Ameaça, base abandonada, fora da base ou falta de estoque impedem consumo. Disponibilidade é consultada no ato e o débito ocorre antes do alívio.
- Limiar de 90%, acesso ao estoque dos membros e desempate são políticas DEV provisórias. Não há cotas/reserva do jogador, navegação até recursos distantes, descanso efetivo, ferimentos, auxílio, defesa ou busca autônoma externa. Ainda não é uma IA completa de sobrevivência.

## Verificação

Ambiente Godot 4.8 stable, headless, XDG isolado. Importação do projeto sem erros.
Regresso integral: 72/72 scripts `OzGame/tests/test*.gd` passaram com `--headless --fixed-fps 60`; teste de checkpoint final ampliado para 49 verificações e repetido separadamente.
- test_npc_checkpoint.gd: 49 verificações finais, 0 falhas. Inclui migração de geração real, formato binário, save/load F5/F9, continuação idêntica, dados adulterados (inclusive hash recalculado), novo ator entre ciclos, morte, débito, falta de estoque, mochila preservada, ameaça e tarefa ativa.
- test_npc_observer.gd: 33 verificações, 0 falhas.
- test_physiology.gd: 2165 verificações, 0 falhas.

Os testes físicos no EndeavourOS do proprietário (Godot alvo), inclusive plantio delegado C01e, e benchmark comparativo continuam pendentes. Próxima etapa: arbitragem de prioridades e busca física de recursos, com reserva de inventário e prevenção de conflitos.
