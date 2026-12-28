# 0.6.0 Living World — L01, comunidades independentes (DEV)

> **Atualização L03b-R (27/12/2026):** o contrato histórico abaixo antecede a 0.5.0 final. A [reconciliação](LIVING_WORLD_RECONCILIATION.md) usa 32/33 e lê os antigos 29/30/31 sem sobrescrever; preserva R7d e o diretório isolado.

**Estado:** L01, L02a–c e L03a–b parcial (comunidades, trabalho pago e núcleo social) funcionais; não candidata de distribuição. Desenvolvida sobre a candidata Shelter 0.5.0 (PR #138, revisão `18616cea090b68970e09420d33b1d02ec69be234`), sem merge ou mudança de versão. A arte, o mapa, os estoques iniciais e os controles continuam provisórios.

## Executar

A partir do repositório, com Godot instalado:

```sh
godot --path OzGame -- --oz-outbreak --oz-shelter --oz-living-world
```

O perfil usa os controles de Shelter e salva em `user://living-world-play/v1` (F5/F9). O schema 31 aceita as gerações 29 e 30 sem reescrever seus bytes; somente um novo F5 publica uma geração 31. Os cinco perfis anteriores não são convertidos nem sobrescritos. Faça backup do diretório antes de testar; os leitores 29/30 não abrem a geração 31. O teste automatizado é:

```sh
godot --headless --fixed-fps 60 --path OzGame --script res://tests/test_living_world.gd -- --oz-outbreak --oz-shelter --oz-living-world
```

## Contrato implementado

- Dois assentamentos de três moradores (chunks 0,0 e 1,1 em mundos novos, provisórios, dentro da área de construção existente). O assentamento ocidental foi aproximado dos depósitos finitos existentes; o território salvo em L01/L02a (-2,-2) não é alterado. A comunidade oriental também começa com uma barricada preexistente com 50/100 HP, exclusivamente na geração. A criação não seleciona uma base do jogador.
- Uma única identidade de ator, lista de membros, território, estado fisiológico e inventário por entidade: reutilização do registro, quadro comunitário e estoque de Shelter. Cada comunidade começa com 12 unidades de água, 12 de comida, 4 de madeira e 3 sementes, exclusivamente na geração. Salvamento, carregamento e esgotamento não recriam esse estoque.
- O fundador é persistente; L03 oferece sucessão independente da propriedade. Propriedade não se transfere pela presença do jogador. Ações de ocupação, abandono, expansão, saque por transferência de estoque, construção/reparo local e recrutamento de residente independente são recusadas. Esta política é provisória até diplomacia e consentimento.
- NPCs próximos executam as rotinas já existentes de Shelter. A comunidade oriental nasce com uma célula planejada de cultivo (somente em mundo novo, sem resemear saves L01). NPCs realmente fora da região de streaming podem consumir apenas rações críticas do estoque real, se estiverem no território, perto do ponto de estoque e fora de região com infectados transformados. A fisiologia existente progride uma única vez. Sem teletransporte, sem recurso grátis recorrente, sem processamento remoto de um NPC excluído apenas pelo limite de renderização. Uma reserva mínima segue a política de Shelter.
- L02a usa a mesma transação agrícola de Shelter para plantio, irrigação e colheita remota: necessidades/ferimentos, alcance real, terreno, capacidade, clima e maturação existentes; uma ação por trabalhador e reserva de célula por intervalo, sem teletransporte. Se o trabalhador longe da célula não puder alcançá-la fisicamente, tenta o roteador de Shelter com seu limite de busca. A cada 60 ticks, a lógica remota processa IDs estáveis. No perfil anterior, a verificação barata de existência de comunidade independente impede a passagem remota. Não há mudança de frequência de física/renderização.
- L02b–c: ração crítica → retorno de carga → reparo → agricultura → coleta → retorno. O trabalho remoto usa os mesmos métodos de acesso, reparo (+25 HP por material), planejamento agrícola, coleta e depósito do perfil próximo; reparos/cultivos reservam células e coleta reserva fontes no intervalo. Carga de uma unidade: débito do depósito real, registro existente em trânsito, crédito somente no território de destino e dentro do alcance. Uma capacidade lotada mantém a carga. Nenhum alimento perecível é transportado. Sem novas expedições remotas.
- Movimento remoto limitado a uma etapa cardinal validada de até 8 px por 60 ticks, no mesmo chunk não transmitido; prioriza ração e não entra em região com infectado transformado. Cada tentativa de navegação reutiliza o limite de 160 expansões e no máximo três alvos por categoria/worker; não simula rotas de viagem intermunicipal. A passada remota não muda a cadência próxima (6 ticks) nem a cadência de observação fisiológica. Deslocamento remoto observado entre duas amostras inativas tem o mesmo custo WALK. A fisiologia do próprio handoff permanece conservadora; não há equivalência temporal completa (60 vs 6 ticks).
- Schema 29 encapsula os codecs prévios com SHA-256 e limites fixos. O carregamento valida referências, propriedade, fundador, base ativa e incompatibilidade com o grupo do jogador antes de trocar o estado vivo.

## Próximos marcos (ordem de dependência)

1. L02a–c: transações de trabalho remoto locais ao chunk (agricultura, reparo, logística), conservação e handoff implementados. Pendentes testes prolongados de equivalência temporal, segurança, sobrevivência remota e carga máxima; rotas entre chunks e ampliação da área de construção ficam para evolução versionada (atual: 64x64 células).
2. L03a: identidade, personalidade, medo/estresse, prática, confiança de contato e sucessão inicial implementados. L03b parcial: vínculos direcionais, confiança no jogador, aprendizado informal, idade por calendário e preferência de trabalho foram implementados; famílias dinâmicas, adesão/saída e políticas de liderança continuam pendentes. Consulte [L03a](LIVING_WORLD_L03.md) e [L03b](LIVING_WORLD_L03B.md).
3. L04: economia e trocas conservativas, logística de trânsito, migração e facções; evitar conhecer estoques ou ameaças sem fonte observada.
4. L05: eventos regionais, infraestrutura e eras com transições causais, diplomacia, objetivos, interface provisória.
5. L06: revisão total, testes de equivalência, limites de memória/CPU, saves, regressão, candidato 0.6.0 e pacote Linux somente após disponibilidade da toolchain e integração autorizada da 0.5.0.

A produção, o reparo e o transporte de suprimentos remotos dentro do chunk estão funcionais. Ainda não há cadeia econômica regional completa, travessia autônoma remota entre chunks, migração, comércio, facções ou diplomacia. A sucessão inicial funciona, sem adesão/migração dinâmica. L01/L02a–c/L03a–b são incrementos funcionais, não o aceite da 0.6.0. Os testes headless não substituem o teste gráfico/físico em EndeavourOS e RTX 2050.

## Evidências iniciais

- Godot local 4.8.stable (não equivale ao pin CI 4.7.2).
- L01/L02a: 56 verificações, zero falhas; inicialização headless até 180 frames.
- Cobertura: identidade, associação exclusiva, propriedade protegida, reserva finita, continuidade F5/F9, schema incompatível, digest, rejeição atômica de proprietários inválidos, exclusividade de processamento próximo/distante, débito real sem tocar no inventário do jogador, plantio/irrigação/colheita remotos pagos, ausência de replantio no mesmo intervalo, persistência de cultivo remoto e bloqueio ao reativar a região. Maturidade e umidade foram injetadas como fixture das transações de colheita/irrigação; as suítes agrícolas anteriores verificam crescimento natural, clima e maturação.
- CI adicionada para este perfil de desenvolvimento; resultado oficial depende da execução remota.

- Regressão local: 84/84 suítes Godot anteriores, sem erros de script; 53/54 testes Python da descoberta ampla. A falha isolada no teste legado `test_survival_version.test_actual_metadata` exige metadados 0.4.0 em uma árvore 0.5.0 e foi reproduzida na própria candidata Shelter, sem alteração de verificador para mascará-la.

## Evidências L02b–c (21/12/2026)

- Pai GitHub: `3f8f13b1d0c92f79867dcc18210359fe54359501` (CI core aprovada, run 50839454448). Trabalho isolado; não altera PR #138, main, tags, metadados de versão nem paths de saves.
- Godot 4.8 local: **79 verificações / 0 falhas**, inclusive uma reserva por célula, reparo finito, caminhada de até 8 px e custo fisiológico, carga real, conservação de bandagens/pedras, estoque e pack, save em trânsito, reexecução determinística e entrega pelo caminho próximo após handoff. O teste de economia remove os infectados/stress locais como fixture, sem aumentar recursos ou manipular o estoque/carga.
- Compatibilidade testada cruzando a árvore L02a `57d1c73300440b2bdb0cc6042dcd112cbcf1ce08` e a revisão L02b–c: save binário gerado pelo executável anterior, lido/restaurado no atual, igualdade exata do estado, posição antiga do assentamento e ausência da barricada preservadas; SHA-256 da fixture `d0fbd5ea94b35231ed7a2ea706597c8c9e87fdbddb4b4f6ee515239c1d4078e1`. A fixture foi temporária, não faz parte do pacote.
- A frequência remota é de 1/10 da frequência próxima, com limites de trabalho por trabalhador/intervalo; isso limita a quantidade de rotas, não constitui medição de ganho de FPS ou benchmark de carga. Ainda não há teste físico.
- Python scripts: 53/54; mesma falha legada de pin de versão 0.4.0 já reproduzida em 0.5.0. Não foi alterada.
- Regressão desta árvore: **84/84 suítes Godot anteriores** (XDG separado por teste, sem erros de script), mais Living World 79/79 e smoke Living World de 180 frames headless (saída 0). CI oficial 4.7.2 aprovada para L02b–c, run 50889612133 (head `3b7dea4b5db1615c87f177a9af79a6f4edf11660`).
