# Shelter DEV — R4 (diagnóstico e correção de desempenho)

19/12/2026. PR de consolidação #119; base da correção H06k:
b964b269fe202a3adcdbd4dacf29d769a16cd62f.

## Evidência física anterior

RTX 2050, Godot 4.7.2, OpenGL Compatibility, X11, janela 1920×1080,
viewport 640×360, cap 60 FPS e 1800 amostras.

| Execução | VSync | Média FPS | 1% low FPS | p99 ms | stalls >=100 ms |
|---|---|---:|---:|---:|---:|
| R1 Shelter | off | 60.0026 | 39.1337 | 25.170 | 0 |
| R2 Shelter 1 | off | 59.9954 | 39.0602 | 25.140 | 0 |
| R2 Shelter 2 | off | 60.0025 | 39.6159 | 25.019 | 0 |
| R2 Shelter 3 | off | 60.0028 | 39.0224 | 25.061 | 0 |
| R3 Foundation | off | 60.0019 | 57.2390 | 17.319 | 0 |
| R3 Shelter 1 | on | 60.0024 | 39.1470 | 25.139 | 0 |
| R3 Shelter 2 | on | 60.0028 | 39.4203 | 25.063 | 0 |

Shelter em todas as execuções: 24 estruturas, 9 entidades ativas no
pico, 1799 ticks amostrados. R3 mostrou que VSync não explica a
diferença de forma suficiente, mas não isolou sozinho o subsistema
causador. Critério provisório de 1% low >= 40 FPS não foi alterado.

## Gargalo observado e alteração

Na fase de IA, a percepção e o movimento consultam a geometria do
Shelter. A implementação anterior percorria todos os pontos
arredondados da linha mesmo quando as estruturas estavam distantes.
Cada ponto consultava até nove células.

A consulta de Shelter agora calcula o envelope inclusivo dos
extremos, expandido pela mesma folga do pé, e consulta diretamente
as células potenciais na geometria autoritativa. Se nenhuma estrutura
fechada puder intersectar o envelope, retorna livre; caso contrário
executa exatamente a amostragem original. Não há cache de geometria,
redução de precisão, alteração de tick, mudança de IA, retirada de
estruturas ou mudança de schema. Portões abertos e células ignoradas
mantêm o contrato; os limites do mundo continuam verificados.

## Evidência de desenvolvimento

Godot 4.8 headless, fixture de 24 estruturas, 120 ticks de aquecimento
e 1800 ticks medidos via perfil de fases existente. CPU wall-time
do script somente, não tempo de GPU nem FPS nativo. Uma execução
anterior e uma posterior (medições indicativas, não garantia física):

| Fase/percentil | Antes (ms) | Depois (ms) |
|---|---:|---:|
| Simulação nos ticks de IA, p50 | 2.315 | 0.322 |
| Simulação nos ticks de IA, p95 | 3.020 | 1.011 |
| Cena em todos os ticks, p95 | 3.162 | 1.051 |
| Cena em todos os ticks, p99 | 3.636 | 1.520 |

- Comparação de estado: 320 hashes idênticos a cada sexto tick,
  ao longo de 1920 ticks; relógio, atores, regiões, controlador,
  estruturas, sobrevivência, manutenção, energia e agricultura.
- Nova suíte diferencial de geometria: 16571 verificações, zero falhas,
  contra o algoritmo de referência pixel a pixel, com linhas,
  extremos, cantos, células negativas, portões abertos/fechados,
  destruição, célula ignorada, fora do mundo, piso superior e restore.
- Todas as 69 suítes locais: 102748 verificações, zero falhas.
- A CI oficial Godot 4.7.2 deve executar também a nova suíte.
- A RTX 2050 deve repetir o benchmark com a revisão R4 exata, antes
  de gameplay físico/F5-F9 e autorização de merge. Esta análise não
  garante FPS nativo. Não baixar o limite para encerrar a homologação.
