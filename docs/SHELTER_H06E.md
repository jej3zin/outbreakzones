# Shelter H06e — Sementes nativas e schema 11

## Escopo de gameplay
- Item de inventário real `seed` (Sementes), 10g / 20ml por unidade, limite de 50; não comestível. Um tipo genérico inicial, não um catálogo de espécies ou balanceamento final.
- Topologia Shelter v2: três fontes originais intactas e quarta fonte selada em estrada (32,80), com seis sementes iniciais. A posição não conflita com nenhuma célula permitida de construção/cultivo. A fonte é sujeita às mesmas verificações, raio e capacidade que os demais contêineres; pode conter outros itens nas transferências. Ícone pixel-art provisório desenhado por código, sem novos assets externos.
- G coleta; 7 seleciona Sementes no estoque; 8 deposita, 9 retira; J planta com 1 semente + 1 água; K irriga com 1 água; M colhe 3 alimentos + 2 sementes. A produção é uma única transação: se um dos itens exceder os limites do estoque, nada é creditado e a planta permanece. A colheita remove a parcela somente após sucesso. As regras de clima e maturidade H06d continuam iguais. Sementes são finitas e podem ser perdidas em cultivos malsucedidos; não há ressuprimento gratuito.
- O perfil Survival não recebe fonte nem sementes. O proxy de alimento permanece apenas nos candidatos/fixtures legados v1; ao carregar qualquer save Shelter anterior pelo perfil jogável ele migra para v2, e a receita antiga não é usada.

## Persistência
- Schema 11 preserva a estrutura completa validada, com topologia v2. No formato binário, encapsula payload canônico schema 10 (topologia v1 sem sementes), quatro quantidades de sementes (mochila + três fontes), oito contagens da quarta fonte e linhas ordenadas de sementes por base. Estoques contendo apenas sementes também são reconstruídos. A reconstrução valida capacidade conjunta, identidade, limites e topologia; não descarta itens desconhecidos em formatos antigos/novos.
- Schema 5–10 carrega e migra deterministicamente com a quarta fonte inicial. Recursos, corpos, estruturas e plantações existentes são preservados. A fonte inicial é criada somente na migração de um save legado ou em um novo jogo; saves schema 11 conservam as quantidades reais e não reabastecem. F5/F9 usam o mesmo diretório e gerações imutáveis; escritores antigos não podem sobrescrever o novo schema. Recuperação de geração corrompida mantém histórico anterior.
- Validações internas de snapshots aceitam a topologia v2 sob o envelope atual, mas formatos binários antigos recusam a topologia e itens novos para evitar perdas silenciosas. Geração e SHA-256 verificados como nos schemas anteriores.

## Evidências
Godot 4.8 headless; 60 suítes executadas, 59 inteiramente aprovadas (85.413 verificações), recorte Shelter + Survival Session/Scene + Outbreak Simulation: 27 suítes, 2.122 verificações, zero falhas. Nova suíte de sementes: 79 verificações. Inclui migração de todos os seis schemas anteriores, sementes em mochila/fontes/estoque exclusivo, débito sem comida, crédito atômico do par, HUD e coleta real, persistência, corrupção, capacidade conjunta, geração anterior e recusa de downgrade.

A única suíte restante de textura apresenta as mesmas sete falhas de dimensão observadas na H06d devido aos sete PNGs temporários da cópia local. Nenhum asset do repositório foi alterado; PR #111 aprovada nos dois fluxos oficiais com assets originais. CI nova usa Godot 4.7.2; homologação física/visual RTX 2050 segue pendente.

Sem alterações na main, tags ou releases.
