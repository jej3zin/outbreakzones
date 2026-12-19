# Shelter H06g — alimentos, validade e conservação DEV

Base: H06f, PR #113 (`c7fbd5db359a101b05319ec1f669b73c31e34d81`).

## Política de gameplay provisória

| Item | Validade em viradas de dia | Redução de fome (unidades internas) |
|---|---:|---:|
| Comida genérica anterior | Não expira neste estágio | 27000 |
| Vegetal (colheita genérica nova) | 4 | 27000 |
| Cenoura | 5 | 18000 |
| Milho | 3 | 27000 |
| Porção seca | 20 | 27000 |

Valores ficcionais do jogo, não recomendações alimentares reais. A comida genérica anterior não tem espécie ou data conhecida; preserva sua quantidade e comportamento em saves migrados. Todas as novas colheitas são perecíveis, inclusive a variedade genérica. A validade diminui exatamente uma vez a cada meia-noite simulada, mesmo no sono; não depende do relógio real. Alimentos vencidos são removidos, sem gerar resíduos nesta etapa. Não há influência adicional de temperatura ou refrigeração nesta versão.

## Comandos e conservação

- 1 consome primeiro o alimento de menor validade remanescente, com desempate pela ordem fixa do catálogo. Comida genérica é o fallback.
- G coleta; 7 seleciona o tipo, 8 guarda, 9 retira. Transferências são FEFO (lote que expira primeiro), sem renovar validade.
- V, com um vegetal/cenoura/milho selecionado no estoque da base local, realiza a receita fictícia DEV: 2 porções frescas do tipo selecionado + 1 madeira = 1 porção seca. Não é permitida nova secagem do alimento já preservado. A transação é indivisível e respeita quantidade, massa e volume.
- O HUD exibe quantidades por tipo e menor validade remanescente dos lotes selecionados na base e na mochila. Os ícones diferenciam os alimentos.
- F5/F9 preservam as quantidades e os lotes, sem restauração parcial. Estoques abandonados e caixas fechadas também envelhecem.

## Persistência e isolamento

Schema 13 / topologia 4, inventário schema 2 somente no perfil Shelter novo. A topologia física de cinco fontes não muda. Migração dos formatos 5–12 em candidata independente e idempotente; não inventa alimentos nem idades antigas. O codec preserva o payload schema 12 e acrescenta registros de lotes de tamanho fixo (32 buckets de quantidade por localização, 38 localizações máximas). Lotes são validados contra os limites de quantidade e massa/volume do inventário reconstruído. O escritor antigo não sobrescreve o novo formato, e a recuperação mantém a geração válida anterior. Outros perfis continuam com seu inventário e formato anteriores.

## Evidência de desenvolvimento

- Godot 4.8 headless: 62 suítes, 85.664 verificações, nenhuma falha, incluindo rerun final de 88 verificações de checkpoint e 48 de cena de agricultura após ajustes.
- Cobertura de validade, FEFO, transferência com múltiplos lotes, rejeição de capacidade, preservação, colheita por espécie, madrugada real de simulação, consumo, validade em estoque abandonado e em fonte fechada, validação de schema, recuperação e migração.
- Workflow oficial fixado em Godot 4.7.2. A homologação gráfica na RTX 2050 física continua pendente.
- PR empilhada sobre #113; sem merge, tag, release ou alteração na main.
