# H06k — Revisão integrada de autonomia (DEV)

Data de referência: 19/12/2026. Base: H06j, PR #117, commit
a7248a0cdf05dea471685b19d875dac9d50835c8.

## Correção

O agendador de sobrevivência recusa perfis térmicos com subsistemas
incompletos (abrigo, manutenção, energia e agricultura), antes de
avançar o relógio ou alterar o inventário. Isso evita envelhecimento
do estoque do jogador sem a correspondente liquidação do estoque
das bases e dos sistemas de energia e cultivo. Perfis anteriores
continuam com seus contratos existentes. Schema 16 permanece inalterado.

## Validação integrada

A nova suíte test_shelter_autonomy_integration.gd percorre o relógio
real do simulador do fim do dia 14 até o meio-dia do dia 18, sem
fabricar estoque, carga, água, planta madura ou prazos de tratamento
por edição de checkpoint. O cenário é determinístico, com calendário
e posição iniciais definidos pela fixture.

- 378.001 ticks do simulador e 22 intervalos energéticos:
  11 com refrigeração atendida e 11 sem refrigeração.
- Recursos iniciais: 10 madeiras, 4 pedras, 2 tecidos e 6 sucatas;
  instalação paga de painel solar, bateria, lâmpada, refrigerador,
  coletor de chuva e tratamento de água; saldo de 4 madeiras.
- Três variedades de cultivo, chuva, irrigação manual e automática,
  colheita, conservação, lotes alimentares e envelhecimento térmico.
- Dois ciclos pagos de tratamento de água e retirada/consumo de água.
- Isolamento de uma segunda base, prioridade da refrigeração,
  reconciliação de geração, demanda e carga em todos os intervalos.
- Save/Load completo no schema 16 com tratamento pendente, estoque,
  lotes, energia, reservatório, cultivos e geração imutável do save.
- Rejeição de avanço com autoridades de manutenção, energia
  ou agricultura incompletas, sem mudança de estado.

Evidência de execução no ambiente de desenvolvimento (Godot 4.8):
141 verificações integradas, zero falhas; 68 suítes no total,
86.177 verificações, zero falhas.
O workflow oficial executa a suíte também com Godot 4.7.2.
A homologação gráfica no computador do jogador não foi efetuada
neste ambiente.

## Preparação de consolidação

Na inspeção anterior a H06k, as 28 PRs #90–#117 estavam abertas,
em draft, sem merge e com mergeabilidade indicada pelo GitHub.
A cadeia de branches e SHAs de base/cabeça era contínua: #90–#107
(H01–H05), #108–#117 (H06a–H06j). A ponta H06j estava 107 commits
à frente e zero atrás de main, com ancestral comum
23de94a8e55cc6fc5d2283538f3c20f36531dd27.

H06k é um incremento sobre essa ponta, não um merge em main.
Antes de consolidar:
1. Verificar CI de push e pull_request na ponta exata.
2. Homologar em Linux/EndeavourOS, Godot 4.7.2, RTX 2050, 1920×1080,
   limite de 60 FPS: inicialização/encerramento; instalação e controles
   dos seis equipamentos; ciclos de energia, água e cultivo;
   atravessar perda e retorno de energia; F5/F9 com tratamento
   pendente; estabilidade de FPS e ausência de erros críticos.
3. Aguardar aprovação; comparar novamente a ponta com main e conferir
   ancestralidade e conflitos. Recomenda-se uma PR consolidada para
   main preservando o histórico (merge sem squash), sem fechar os
   drafts anteriores antes de verificar a integração.
4. Revalidar main pós-merge; só então avaliar a próxima etapa e eventual
   release de desenvolvimento.

## Limites

O cenário valida a interação de sistemas e a conservação de recursos
durante a janela observada; não prova sobrevivência indefinidamente.
Materiais e insumos iniciais são finitos, e recursos essenciais
dependem de reposição e de condições ambientais. Equipamentos
ainda utilizam representação DEV. H06k não altera balanceamento,
design visual, versão da release ou schema de persistência.
