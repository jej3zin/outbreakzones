# Foundation R4 — ciclo de vida do launcher

Base R3 79c62d00b604df45bb5ce405625f059ca89f463d; lockfiles preservados. R4 em branch independente, não modifica os artefatos locais R1.

## Controles
- Trava de arquivo do SO via Rust File::try_lock, mantida por toda a vida do launcher. Escopo: launchers R4 que cooperam, na mesma raiz local. Não excluir launcher.lock; arquivo persistente é normal, trava do SO é liberada ao fechar/morrer.
- Marcador game-session.pending criado exclusivamente antes de spawn, sincronizado; removido após saída observada do filho ou falha de spawn. Marcador restante após crash/erro bloqueia nova execução, inclusive quando executável desaparece. Nunca matar PID desconhecido nem remover marcador automaticamente na inicialização.
- Log local launcher-events.log, máximo 128 KiB, reinicia ao atingir limite; apenas eventos fixos, timestamp, PID/código de saída. Erro de log visível, não interrompe jogo. Não captura stdout/stderr do jogo, não há upload/telemetria.
- Testes: exclusão de instâncias, persistência do marcador, bloqueio de sessão abandonada, falha de spawn e limpeza, 20 ciclos de fixture, limite do log, regressões R2.

## Recuperação manual (DEV)
Se houver recuperação requerida, feche OzGame normalmente se estiver aberto e feche o launcher. Se houver dúvida sobre processos remanescentes, reinicie o computador antes de continuar. Após assegurar que nenhuma instância de OzGame/OzLauncher está ativa, renomeie apenas o arquivo game-session.pending exibido no launcher para um nome de backup distinto, sem apagar outros arquivos. Abra R4 novamente. Nunca remova launcher.lock durante execução. Não sobrescrever saves, binários ou instalações. Não executar launcher R1/R2 em paralelo durante testes R4.

## Limites
Esta é exclusão cooperativa por diretório, não singleton global de todo o computador; executáveis iniciados diretamente, outras versões antigas, outros diretórios e processos maliciosos do mesmo usuário não são controlados. Crash do launcher pode deixar o filho ativo; marcador impede relaunch cooperativo, não reanexa, não encerra automaticamente, não garante árvore de filhos nem durabilidade contra toda falha de energia (Windows não sincroniza diretório aqui). Arquivos de controle sob raiz local confiável; sem proteção contra troca concorrente por processo hostil. Testes automatizados usam fixtures, não 20 ciclos reais de OzGame. Validação CI pendente, UI e teste real de recuperação pendentes. Assinaturas, logs do jogo, revisão de licenças e desempenho continuam abertas. Nenhum merge/release.
