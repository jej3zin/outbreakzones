# H07b R3 — reparo local de Shelter DEV

Base de desenvolvimento: PR #123, diagnóstico R2. Somente o slot Shelter tem identidade dedicada e inventário fechado. Os quatro modos anteriores continuam com diagnóstico. Sem download, instalação inicial, atualização de versão ou publicação.

## Confiança e operação

1. Feche todas as instâncias do jogo, inclusive as abertas diretamente. O Launcher controla a própria sessão e o marcador compartilhado. Não detecta processos independentes.
2. Obtenha o preview da mesma plataforma e revisão de uma execução confiável. Confira a procedência e o inventário fora do slot danificado. Na cópia de referência independente, obtenha o hash do próprio manifesto com `sha256sum SHA256SUMS.txt` no Linux ou `Get-FileHash .\SHA256SUMS.txt -Algorithm SHA256` no PowerShell. Não derive a referência do slot danificado ou da pasta de reparo.
3. Em Shelter DEV, abra Reparar e copie os seis arquivos para a pasta indicada, mantendo a permissão de execução no Linux. Informe o hash de 64 dígitos e confirme. O hash vincula a operação aos bytes escolhidos pelo usuário. Não comprova autoria nem substitui assinatura. Se não tiver referência confiável, pare.
4. A revisão instalada precisa coincidir ou o manifesto instalado precisa corresponder à referência. Se ambos estiverem indisponíveis, o reparo é recusado. Dados extras, links e pontos de nova análise no inventário bloqueiam a troca. Preserve dados personalizados fora do slot. Não altere arquivos durante a operação.

## Recuperação e limites

O backend usa a pasta de dados da aplicação e nomes fixos. A origem fica em repair-source/versions/shelter-dev. O trabalho ocorre em versions/.shelter-repair no mesmo volume do destino. É necessário espaço para uma cópia integral. Erros de escrita e sincronização abortam antes de mover o original. O destino anterior passa para previous, o candidato verificado assume o slot e é verificado novamente. O diretório de trabalho é renomeado para shelter-history-<instante> e a cópia anterior permanece em previous. Não há expurgo automático.

Depois de uma interrupção, informe a mesma referência e retome. Antes da primeira troca, o estágio abandonado é arquivado. Entre trocas, o original retorna ao lugar e pode ainda precisar de reparo. Depois da promoção, a referência valida o resultado ou o original é restaurado quando a origem confere. Em erro de acesso ou conflito, preserve as pastas e confira o conteúdo antes de intervir. A recuperação cobre interrupção de processo. Não há garantia contra falha física, perda de energia com metadados em cache ou concorrência hostil do mesmo usuário.

## Aceite

Usar perfil descartável e preview verificado. Alterar apenas o PCK de teste, verificar a recusa de início, reparar e repetir o diagnóstico e a abertura. Conferir histórico, demais slots e perfis. Repetir com referência errada, origem adulterada, sessão ativa e arquivo extra. A suíte Rust injeta erros de escrita e promoção e simula estados no disco entre renomeações. O aceite gráfico permanece separado.

## R4 — proteção dos dados do usuário

O reparo só gerencia os seis nomes do inventário Shelter. A validação percorre também os níveis internos de .shelter-repair antes da retomada, promoção, limpeza e arquivamento. Se houver conteúdo desconhecido, preserve a pasta e faça uma cópia externa dos dados pessoais antes de qualquer intervenção manual. Nunca apague previous para destravar o launcher. Arquivos extras no destino impedem a troca. A limpeza de uma tentativa nova usa a lista de arquivos cuja criação exclusiva foi bem-sucedida. Em colisão, o arquivo preexistente permanece no lugar.

Testes automatizados usam dados sintéticos em diretórios temporários. Comparam bytes de dez arquivos representando saves, configuração, mod, histórico e modos vizinhos no sucesso, repetição, falhas e recuperação. Exercitam também conteúdo extra durante a cópia, colisão e retomada com subpastas inesperadas. Não há migração, leitura ou backup automático do perfil real. O histórico guarda apenas o slot anterior. Mantém-se o limite de concorrência descrito acima.

No aceite gráfico, use um perfil de teste independente. Compare o inventário e os hashes dos dados pessoais antes e depois do reparo, antes de iniciar o jogo novamente. Confirme a recusa com um mod de teste dentro do slot. Nunca faça testes destrutivos em saves reais.
