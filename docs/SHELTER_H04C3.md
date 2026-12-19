# Shelter H04c3 — validação gráfica

Base H04c2 ce538fd6c5a81c44c427476537d4245301fdaac1 (PR #100): CI PR 50068186438 e push 50068173841 success; 1060 verificações Shelter. Cache: 82441 us vs 340 us para 2000 consultas inalteradas com 512 estruturas, cerca de 242x no microbenchmark; não equivale a FPS.

Novo benchmark explícito `--oz-outbreak --oz-shelter --oz-shelter-perf`: 24 estruturas sintéticas (barricadas, muros, portões), corpos reais projetados, jogador imóvel, simulação e NPCs ativos. Comandos e salvamento desativados; fixture não representa construção paga. Reutiliza 120 intervalos de aquecimento e 1800 amostras do FrameProbe. Relata FPS médio, p50/p95/p99, 1% low, stalls, adaptador, resolução e avanço da simulação. Teste headless verifica preparação, isolamento e estabilidade; CI gráfico Xvfb 1920x1080 usa renderização Mesa por software, sem equivaler a GPU física. Nenhuma meta de FPS em software; exige relatório e carga completos.

Após CI e exportação, comando local no executável DEV (não na release 0.4.0):
```bash
__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia ./OzGame --fullscreen --resolution 1920x1080 --max-fps 60 -- --oz-outbreak --oz-shelter --oz-shelter-perf
```
Confirmar adaptador NVIDIA no relatório, não presumir offload. Homologação manual da construção, reparos, portões e F5/F9 permanece necessária em ambiente local. Não extrapolar benchmark controlado para carga máxima de 512 estruturas ou 256 NPCs. CI H04c3 pendente. Main/tag/release intactas.
