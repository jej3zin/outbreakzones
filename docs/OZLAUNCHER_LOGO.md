# OzLauncher — identidade visual V1.0

**APROVADO pelo proprietário em 26/12/2026.**

- Mascote: Shiba, conforme arte canônica, latindo para a esquerda; cabeça e parte do pescoço, sem corpo inteiro.
- Emblema circular metálico, cenário pós-apocalíptico, bandeira vermelha com símbolo de risco biológico.
- Texto: OUTBREAK ZONES; sem a palavra LAUNCHER.
- Arte operacional: PNG RGBA, 64 × 64 pixels; ampliação por nearest-neighbor, sem suavização.
- Arquivo aprovado: `OzLauncher-logo-64.png`.
- SHA-256: `a59067aa14d0f031d25b9370ebd50b97e82c40ecfce8d2d47226f1ad1c9fb92f`.

## Integração técnica

- Fonte oficial do ícone de sistema e favicon: [`OzLauncher/src-tauri/icons/icon.png`](../OzLauncher/src-tauri/icons/icon.png), bytes idênticos ao PNG aprovado.
- `icon.ico`: derivação para Windows, sem suavização, com resoluções 16, 32, 48, 64, 128 e 256 px.
- R2 ampliava o PNG 64 × 64 na tela inicial; R3 usa uma derivação de maior resolução da arte original exclusivamente na interface. O favicon e o ícone nativo continuam usando o PNG oficial de 64 × 64.
- Tauri continua usando os caminhos existentes em `tauri.conf.json`. Não alterar a política de empacotamento (`bundle.active: false`).
- R1: build Linux/Windows e 8 workflows passaram; proprietário confirmou a logo interna, mas o ícone externo Linux não apareceu. R2: 8 workflows passaram; proprietário aprovou a interface por teste físico com captura de tela em 26/12/2026, solicitando maior qualidade do emblema e wallpaper. Ícone externo GNOME ainda sem confirmação explícita. Sem mudanças na lógica de execução ou nos saves.

## Interface R2 — aprovada em 26/12/2026

Referência visual: [Lançador Outbreak Zones ao Entardecer(1).png](https://chatgpt.com/library?file_id=libfile_819bd1be479c8191904be8e729c921d2&account_id=personal). Wallpaper isolado: [Pôr do Sol Sobre a Zona de Surto.png](https://chatgpt.com/library?file_id=libfile_a076b8b9cff48191b999a8234f17421c&account_id=personal). Export WebP 1672 × 941, SHA-256 `7da46df8de7aebf9c042c36f6d8466c4571ef18d2eac7e271d984971b3d096a9` (compressão com perdas, sem recorte/recomposição do original). Título em CSS, símbolo de risco biológico, botão vermelho Jogar, emblema na esquerda, estado local real à direita. Não mostrar versões fictícias nem indicar atualização remota inexistente. Engrenagem abre os modos e ferramentas existentes; nenhum comando funcional removido. Barra de título nativa preservada, sem controles de janela falsos.

### Linux

R2 tenta aplicar explicitamente o PNG incorporado à janela via Tauri. Para que o launcher avulso também apareça no menu de aplicativos, execute, a partir do repositório, `bash OzLauncher/scripts/register-linux-desktop.sh /caminho/para/ozlauncher`. O script registra o ícone de 64 px e a entrada desktop no XDG do usuário, sem sudo; não instala dependências nem altera saves. O caminho deve apontar ao binário estável que se deseja lançar. No GNOME/Wayland, o agrupamento no dock depende também da identidade da janela e deve ser confirmado fisicamente. Para desfazer, remova os dois arquivos registrados (entrada e PNG); não remova arquivos preexistentes do usuário. O bundle Tauri continua desativado.

## R3 — qualidade de imagem

- Original do emblema: [Logo Pixelado: Zona de Surto.png](https://chatgpt.com/library?file_id=libfile_66c23f7d18788191b6abb2ace85f63b6&account_id=personal), 1254 × 1254. SHA-256 `b900559342009926e08d7217fe566e53a930552170fd4ffbdecd9a8c5335695c`.
- Derivação de interface: `OzLauncher/src/assets/shiba-logo-hd.png`, 512 × 512 PNG, redimensionamento Lanczos do original, não ampliação do ícone 64 × 64. SHA-256 `192237251810f2f5a2725726cde50675432f7220d21e9d0289c38fc90a597b12`. Renderização normal do navegador; dimensões visuais e moldura permanecem.
- Wallpaper: substituição do WebP com perdas por WebP lossless 1672 × 941, SHA-256 `4c392c131c0b57755ebba046e3a8551554ee31275c537ac09e23e22db9c693b4`. Comparação de pixels com PNG original (ImageMagick AE = 0); sem inventar detalhe por upscale. A composição e o estilo pixel art permanecem.
- O PNG 64 × 64 de sistema permanece byte a byte igual; nenhuma mudança nos comandos, versões, saves, registro XDG ou política de empacotamento. R3 aprovada pelo proprietário em 26/12/2026; builds nativos Linux e Windows passaram no head R3 `4ee231e`. O reconhecimento externo do ícone no GNOME permanece sem confirmação explícita. A homologação visual não equivale à liberação da distribuição.
