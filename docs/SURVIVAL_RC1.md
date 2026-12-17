# OZ 0.4.0 Survival RC1 — candidata DEV (16/12/2026)

## Base verificada
Main cb7c3ab14b10146a4236900176461cb9f8957d81; Survival consolidado 7e8837c6a7b4b3fec297bf18f95fb52d881914af, 11 commits exclusivos, zero atrás, 33 arquivos. PRs #75–#83 preservadas como histórico de origem; não realizar merge antecipado.

Core da #82 run 49814001727 PASS; #83 run 49814027734, job 153478433835 PASS após tipar explicitamente PackedByteArray do codec opcional. Nove suites Survival: 245 + 117 + 178 + 2077 + 424 + 784 + 262 + 79 + 17 = 4183 verificações, zero falhas. Regressões legadas aprovadas no mesmo job. Benchmark CPU legado 256 registros: p95 1,063 ms, p99 1,471 ms, 32 ativos; não mede Survival nem FPS da RTX2050.

## RC1
Novo gate de smoke gráfico Linux e teste de executáveis Linux/Windows em processos separados: dois saves schema 4, verificação independente de SHA256 e campos, load do mais recente, corrupção e recuperação da geração anterior sem regravar dados. Evidências e export DEV existentes reutilizados; instruções de ativação incluídas. Nenhum teste nativo desta RC1 declarado aprovado antes do novo CI.

## Homologação e limites
Executar exclusivamente em perfil XDG isolado, verificar SHA256SUMS e DEV-REVISION contra SHA efetivo do artefato (PR merge SHA e push SHA podem divergir). Comando: ./OzGame --fullscreen --resolution 1920x1080 --max-fps 60 -- --oz-outbreak --oz-survival. Validar G, 1/2/3, H em abrigo, movimento/corrida/esquiva, dano real, sangramento, chuva, HUD, F5/F9, morte e retorno; medir FPS/frame pacing e memória no hardware alvo. Sem migração automática; perfil separado user://survival-play/v1; não tocar saves anteriores. Launcher não oferece botão Survival próprio; ativação por argumento DEV. Balanceamento, umidade/secagem, HUD final, otimização, distribuição e licenças pendentes. Sem alteração de versão, tag, publicação ou merge. CI completo da candidata, auditoria e aceite do proprietário obrigatórios.
