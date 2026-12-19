# H06h — Refrigeração de estoque DEV

Continuação de H06g, sem mudança na topologia física do mapa ou na história canônica.

## Mecânica
- A base aceita um compartimento refrigerado abstrato. F instala usando 2 madeiras, 2 pedras e 1 tecido do estoque local; Y solicita ligar/desligar. Compra e ativação são distintas. I, O, P e L conservam seus controles.
- O consumo é de 3 unidades abstratas de energia por intervalo de quatro horas, mesmo vazio. Refrigeração precede iluminação (4 unidades); sem energia suficiente, o aparelho não recebe atendimento parcial. Geração solar e bateria mantêm as regras anteriores.
- Até 12 porções frescas que permaneceram no estoque durante todo o intervalo podem receber refrigeração. Prioridade à menor vida restante, com desempate fixo pelo catálogo. O restante envelhece normalmente. Mochila, fontes, alimentos secos e bases sem atendimento elétrico envelhecem normalmente. Mover lotes preserva seu prazo, mas remove a elegibilidade ao benefício daquele intervalo.
- Cada unidade térmica representa duas horas de envelhecimento normal. A cada intervalo completo perdem-se duas unidades (normal) ou uma (refrigerado). O HUD mostra a margem mínima em horas equivalentes de envelhecimento normal, não um prazo garantido. Os parâmetros são provisórios e não representam refrigeração ou segurança alimentar reais.
- A instalação é um sistema da base, não um móvel renderizado/posicionável. Não introduz uma nova fonte de itens, efeitos de temperatura ambiente ou uma cadeia de fabricação realista.

## Persistência
- Topologia 5, checkpoint 14; inventário térmico interno 3 e rede elétrica interna 2. Registros esparsos limitados por escopo, item, quantidade e elegibilidade; validação de capacidade, ordenação, digest e geração.
- Leitura de esquemas 5–13 pelos codecs anteriores; a migração de lotes diários para unidades térmicas conserva o limite anterior de validade à meia-noite (inclusive no meio do dia) sem crédito retroativo de refrigeração.
- As versões antigas não escrevem por cima de uma geração mais nova. F5/F9 usam a mesma autoridade de save, sem alteração destrutiva do arquivo anterior.
- Testes dedicados: seleção dos lotes, limite, transferências, instalação, controles, bateria à noite, falta de energia, migração, corrupção, downgrade e recuperação. Testes de cena revalidam painel, comandos físicos e persistência.
- Homologação gráfica e desempenho em hardware real permanecem separados dos testes headless.
