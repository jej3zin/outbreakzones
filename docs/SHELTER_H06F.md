# Shelter H06f — variedades de cultivo DEV

Base: H06e, PR #112 (`c89a158a8db9f1009541fe35e35d9c69af7fb4c3`).

## Balanceamento provisório

| Cultivo | Dias favoráveis | Faixa térmica do jogo (°C) | Umidade mínima (0–4) | Perda após dias secos consecutivos | Comida | Sementes da própria espécie |
|---|---:|---:|---:|---:|---:|---:|
| Genérica (legado) | 3 | 12–30 | 1 | 3 | 3 | 2 |
| Cenoura | 4 | 8–24 | 1 | 3 | 4 | 2 |
| Milho | 5 | 18–32 | 2 | 2 | 6 | 2 |

Valores de gameplay, não agronomia nem balanceamento definitivo. Cada plantio custa uma semente da espécie e uma água do estoque da base. A irrigação permanece +2 de umidade até 4 por unidade de água. Não há crescimento retroativo no dia do plantio. O clima existente é a única autoridade ambiental. Colher credita comida genérica e sementes da própria espécie atomicamente; se qualquer limite falhar, não há crédito nem remoção do cultivo.

## Controles e apresentação

- G coleta nas fontes próximas, inclusive a quinta fonte de teste (3 sementes de cenoura e 3 de milho).
- C seleciona a espécie (independente do seletor de estoque 7); J planta, K rega, M colhe no estoque local.
- 7 seleciona um item, 8 guarda, 9 retira. As duas novas sementes seguem as mesmas restrições de capacidade, alcance e autoridade.
- Representação em solo e pacotes de sementes com cores distintas; HUD informa a cultura selecionada, progresso, umidade e dias secos.
- F5/F9 preservam espécie, crescimento e recursos. Seleção de interface não é persistida.

## Persistência

Schema 12 / topologia 3. O payload anterior schema 11 é mantido com uma extensão fixa limitada para quantidades, quinta fonte, estoques e registros completos de cultivos (incluindo espécie). Os limites anteriores de 128 cultivos e 16 por base permanecem. O total de espécies é três; a ordem de IDs no registro binário é estável. Saves 5–11 são migrados em uma candidata independente: cultivos anteriores continuam genéricos, nenhuma quantidade anterior muda, a quinta fonte é criada uma única vez fora de terrenos construíveis. O escritor antigo não sobrescreve o formato novo. Não há alteração de outros perfis, main, tags ou releases.

## Evidência de desenvolvimento

- Arquivos de base da PR #112 recuperados e conferidos pelo hash Git, inclusive os sete PNGs de recursos.
- Godot 4.8 headless no ambiente de desenvolvimento: 61 suítes, 85.568 verificações, zero falhas (118 no novo teste de checkpoint, 42 no teste de cena de agricultura; fluxo schema 5 a 12).
- Testes de clima determinístico quente/frio, seca, capacidade, migração de cultivo legado, rejeição de dados forjados, F5/F9, recuperação de geração anterior, C/G/J e projeção de variedades.
- CI oficial usa Godot 4.7.2 fixado; validação gráfica nativa na RTX 2050 ainda depende do ambiente do usuário.
