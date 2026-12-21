# 0.6.0 Living World — L01, comunidades independentes (DEV)

**Estado:** L01 e L02a (agricultura remota inicial) funcionais; não candidata de distribuição. Desenvolvida sobre a candidata Shelter 0.5.0 (PR #138, revisão `18616cea090b68970e09420d33b1d02ec69be234`), sem merge ou mudança de versão. A arte, o mapa, os estoques iniciais e os controles continuam provisórios.

## Executar

A partir do repositório, com Godot instalado:

```sh
godot --path OzGame -- --oz-outbreak --oz-shelter --oz-living-world
```

O perfil usa os controles de Shelter e salva em `user://living-world-play/v1` (F5/F9). Os cinco perfis anteriores não são convertidos nem sobrescritos. O teste automatizado é:

```sh
godot --headless --fixed-fps 60 --path OzGame --script res://tests/test_living_world.gd -- --oz-outbreak --oz-shelter --oz-living-world
```

## Contrato implementado

- Dois assentamentos de três moradores (chunks -2,-2 e 1,1, provisórios, dentro da área de construção existente). A criação não seleciona uma base do jogador.
- Uma única identidade de ator, lista de membros, território, estado fisiológico e inventário por entidade: reutilização do registro, quadro comunitário e estoque de Shelter. Cada comunidade começa com 12 unidades de água, 12 de comida, 4 de madeira e 3 sementes, exclusivamente na geração. Salvamento, carregamento e esgotamento não recriam esse estoque.
- O fundador é persistente, não é ainda um líder eleito. Propriedade não se transfere pela presença do jogador. Ações de ocupação, abandono, expansão, saque por transferência de estoque, construção/reparo local e recrutamento de residente independente são recusadas. Esta política é provisória até diplomacia e consentimento.
- NPCs próximos executam as rotinas já existentes de Shelter. A comunidade oriental nasce com uma célula planejada de cultivo (somente em mundo novo, sem resemear saves L01). NPCs realmente fora da região de streaming podem consumir apenas rações críticas do estoque real, se estiverem no território, perto do ponto de estoque e fora de região com infectados transformados. A fisiologia existente progride uma única vez. Sem movimento fictício, sem recurso grátis recorrente, sem processamento remoto de um NPC excluído apenas pelo limite de renderização. Uma reserva mínima segue a política de Shelter.
- L02a usa a mesma transação agrícola de Shelter para plantio, irrigação e colheita remota: necessidades/ferimentos, alcance real, terreno, capacidade, clima e maturação existentes; uma ação por trabalhador e reserva de célula por intervalo, sem teletransporte. Se o trabalhador longe da célula não puder alcançá-la fisicamente, não inventa rota. A cada 60 ticks, a lógica remota processa IDs estáveis. No perfil anterior, a verificação barata de existência de comunidade independente impede a passagem remota. Não há mudança de frequência de física/renderização.
- Schema 29 encapsula os codecs prévios com SHA-256 e limites fixos. O carregamento valida referências, propriedade, fundador, base ativa e incompatibilidade com o grupo do jogador antes de trocar o estado vivo.

## Próximos marcos (ordem de dependência)

1. L02b–c: completar trabalho remoto pago e limitado (reparo, logística, deslocamento e equivalência; plantio/irrigação/colheita L02a prontos) pelas mesmas regras de estoque/tempo/capacidade. Comparar conservação e handoff próximo/distante. Ampliar área de construção somente com migração explícita e auditoria de geometria; a atual é 64x64 células.
2. L03: identidade e personalidade persistentes, relações, confiança, família, sucessão, autonomia de adesão/saída, emoções e especialização, sem IA externa.
3. L04: economia e trocas conservativas, logística de trânsito, migração e facções; evitar conhecer estoques ou ameaças sem fonte observada.
4. L05: eventos regionais, infraestrutura e eras com transições causais, diplomacia, objetivos, interface provisória.
5. L06: revisão total, testes de equivalência, limites de memória/CPU, saves, regressão, candidato 0.6.0 e pacote Linux somente após disponibilidade da toolchain e integração autorizada da 0.5.0.

A produção agrícola remota inicial está funcional. Não há ainda cadeia econômica remota completa, reparo/logística remotos, simulação de sucessão/migração, comércio, facções ou diplomacia completa. L01/L02a são incrementos funcionais, não o aceite da 0.6.0. Os testes headless não substituem o teste gráfico/físico em EndeavourOS e RTX 2050.

## Evidências iniciais

- Godot local 4.8.stable (não equivale ao pin CI 4.7.2).
- L01/L02a: 56 verificações, zero falhas; inicialização headless até 180 frames.
- Cobertura: identidade, associação exclusiva, propriedade protegida, reserva finita, continuidade F5/F9, schema incompatível, digest, rejeição atômica de proprietários inválidos, exclusividade de processamento próximo/distante, débito real sem tocar no inventário do jogador, plantio/irrigação/colheita remotos pagos, ausência de replantio no mesmo intervalo, persistência de cultivo remoto e bloqueio ao reativar a região. Maturidade e umidade foram injetadas como fixture das transações de colheita/irrigação; as suítes agrícolas anteriores verificam crescimento natural, clima e maturação.
- CI adicionada para este perfil de desenvolvimento; resultado oficial depende da execução remota.

- Regressão local: 84/84 suítes Godot anteriores, sem erros de script; 53/54 testes Python da descoberta ampla. A falha isolada no teste legado `test_survival_version.test_actual_metadata` exige metadados 0.4.0 em uma árvore 0.5.0 e foi reproduzida na própria candidata Shelter, sem alteração de verificador para mascará-la.
