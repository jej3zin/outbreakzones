# Exportação de desenvolvimento — OzGame Foundation

Vinculada a F03 (#4), F07 (#8), F08 (#9); PR empilhada sobre câmera/profundidade (#13), sem alterar main ou Legacy.

## Contrato
Godot 4.7.2 stable, export templates da mesma versão; hashes SHA-256 obtidos da metadata dos assets oficiais do release godotengine/godot-builds. Verificação por digest fixado; não é assinatura independente. CI usa Linux para exportar ambos os alvos x86_64. Exports release são builds DEV não homologados; sem publicação em GitHub Releases. Arte de teste preservada até aceite funcional.

O launcher R1 (PR #14, 52814bb3f05d69829ae15e42b210e6a1144419fd) foi validado pelo proprietário em EndeavourOS, 8/8 itens, sem jogo instalado. O CI deste incremento executa regressões do relógio, movimento, câmera, smoke do projeto e smoke do executável Linux antes do upload dos artefatos. Windows é cross-export, não teste de execução Windows.

## Teste local
Baixe o artefato DEV Linux de um run aprovado e extraia em diretório novo. Na pasta extraída:
```bash
sha256sum -c SHA256SUMS.txt
chmod +x OzGame
./OzGame
```
Para integração, confira o caminho exibido em "Caminho local de desenvolvimento" no OzLauncher. Padrão Linux: `${XDG_DATA_HOME:-$HOME/.local/share}/com.outbreakzones.ozlauncher/versions/foundation/OzGame`. Feche ambos os programas antes de copiar OzGame e OzGame.pck para esse diretório; não sobrescreva arquivos existentes sem backup. Não use sudo. O launcher não precisa ser recompilado para este contrato. No Windows o nome do executável é OzGame.exe, junto de OzGame.pck no caminho de dados exibido pelo launcher.

## Checklist de aceite
- checksum do export; launch independente; renderização/escala e ausência de crash.
- launch pelo launcher, estado/PID, bloqueio de início duplicado na mesma instância.
- WASD, diagonais, Shift/Ctrl, obstáculos, limites, zoom 1/2/3, profundidade/transparência e HUD fixo; sem exigência estética final.
- fechar janela do jogo normalmente, observar estado/código de saída no launcher, reiniciar.
- tentar fechar launcher durante jogo; confirmar que permanece aberto; testar stop com confirmação apenas no cenário sem saves.
- repetir ciclos e registrar ambiente, erros, commit e artefato. Teste de performance quantitativo e Windows gráfico separados.

Nenhum instalador, atualização, assinatura de distribuição, persistência ou singleton global nesta etapa. Sem merge automático. Não declarar aceite local sem relato/evidência real.
