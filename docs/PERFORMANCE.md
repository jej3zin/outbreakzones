# PERFORMANCE — Metas e estratégia de otimização

Revisão 1.0 | 07/12/2026 | Metas homologadas, valores instrumentais propostos. Nenhum benchmark executado nesta entrega.

## 1. Metas

- 60 FPS em Full HD (1920×1080), com qualidade configurável.
- Requisito de RAM pretendido: PC com 8 GB; VRAM alvo 2–4 GB, conforme qualidade. Não confundir memória instalada com consumo do processo.
- Suporte a Linux e Windows; saída HD/FHD/QHD/4K sem perder nitidez, sujeito à capacidade do hardware.
- Simulação distante por relevância, sem carregar mundo inteiro em alta fidelidade.

A 60 FPS, o orçamento total por quadro é aproximadamente 16,67 ms. Meta técnica proposta: medir mediana, p95/p99 de frame time, 1% low, picos e duração de travamentos; perseguir p95 ≤ 16,67 ms no cenário padrão, sem tratar meta como resultado. Hardware de referência, preset, quantidade de entidades e população final pendentes.

## 2. Orçamentos iniciais (hipóteses de profiling)

| Área | Estratégia |
|---|---|
| Renderização | atlas, culling, luzes e partículas limitáveis, evitar overdraw |
| Física | formas simples, layers/masks, ativação por proximidade |
| IA | ticks distribuídos, cache, limites de replanejamento e atualização |
| Navegação | atualização local após alteração, evitar recomputar mapa inteiro |
| Streaming | prefetch, histerese, orçamento de ativação por frame, I/O assíncrono seguro |
| Persistência | deltas por chunk, snapshots consistentes, gravação em lotes |
| Mundo distante | agregados e ticks de baixa frequência com conservação de recursos |
| Memória | cache limitado, descarte de chunks, pools somente quando medidos |

Proposta: medir CPU e GPU separadamente; não somar ingenuamente custos quando executam em paralelo. Não migrar GDScript para C++ sem prova de gargalo, teste de equivalência e medição antes/depois.

## 3. Cenários de benchmark

| ID | Cenário | Métricas |
|---|---|---|
| PERF-01 | Bairro civil diurno | FPS/frame time, CPU, GPU, RAM, VRAM |
| PERF-02 | Noite com luzes, chuva e neblina | frame time, GPU, overdraw |
| PERF-03 | Surto e horda crescente | CPU IA, navegação, física, frame time |
| PERF-04 | Travessia repetida de fronteiras e andares | picos, memória, tempo de streaming |
| PERF-05 | Comunidades com tarefas e logística | ticks, filas, conservação de recursos |
| PERF-06 | Save/load com mundo modificado | duração, tamanho, integridade, travamentos |
| PERF-07 | Sessão longa com clima e eras | vazamentos, drift de relógio, crescimento do save |
| PERF-08 | Instalação/reparo/atualização do launcher | I/O, RAM, recuperação, responsividade |

Usar seed, percurso, população, tempo, preset e hardware fixados. Registrar versões de sistema, driver e motor, build release, resolução, VSync e configurações. Repetir ao menos três vezes como proposta inicial; comparar distribuição e variabilidade. Medir perfis Linux/Windows e modos de renderização selecionados. CI virtualizada pode detectar regressão relativa, mas não comprova FPS em GPU real.

## 4. Critérios e regressões

Proposta de gate: regressão superior a 10% em métrica crítica reproduzível exige investigação, justificativa e revisão; limiar deve ser calibrado pelo ruído dos testes. Sem perda de dados, starvation de tarefas ou alteração de resultado de jogo por otimização. Aceitação final requer perfil de hardware real e cenário de referência homologados. Não publicar requisitos mínimos antes de medições.
