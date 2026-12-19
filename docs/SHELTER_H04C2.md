# Shelter H04c2 — interação e otimização

Base H04c1 7552f7c1e51391e3378c595f2c2422d5aeb302c4 (PR #99), CI PR 50067468580 e push 50067455628 success: 849 verificações Shelter e smoke opt-in.

Revisão monotônica da geometria em construção, destruição, abertura/fechamento e restauração. Cena evita copiar o mapa inteiro a cada tick quando revisão e andar são iguais; dano parcial mantém os corpos. Restauração invalida cache mesmo quando o token coincide. Consultas de geometria vazia pulam varredura dinâmica sem alterar teste estático. Cursor visual identifica célula, terreno incompatível e HP de estruturas; cor neutra não significa autorização de construção. Comando continua validado pela autoridade no tick. Comando Survival concorrente recusado quando há construção pendente.

Testes de cena para HP, cursor e invalidação; benchmark sintético de consulta de projeção com 512 registros e 2000 iterações, equivalência de movimento/percepção sem estruturas. Métrica CPU não representa FPS, e sem garantia de ganho até CI. Teste de gameplay gráfico nativo e medição no equipamento do usuário permanecem pendentes; H04c3 prepara homologação nativa. Main e release preservadas.
