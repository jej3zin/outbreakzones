# OzLauncher — identidade visual V1.0

**APROVADO pelo proprietário em 26/12/2026.**

- Mascote: Shiba, conforme arte canônica, latindo para a esquerda; cabeça e parte do pescoço, sem corpo inteiro.
- Emblema circular metálico, cenário pós-apocalíptico, bandeira vermelha com símbolo de risco biológico.
- Texto: OUTBREAK ZONES; sem a palavra LAUNCHER.
- Arte operacional: PNG RGBA, 64 × 64 pixels; ampliação por nearest-neighbor, sem suavização.
- Arquivo aprovado: `OzLauncher-logo-64.png`.
- SHA-256: `a59067aa14d0f031d25b9370ebd50b97e82c40ecfce8d2d47226f1ad1c9fb92f`.

## Integração técnica

- Fonte operacional única: [`OzLauncher/src-tauri/icons/icon.png`](../OzLauncher/src-tauri/icons/icon.png), bytes idênticos ao PNG aprovado.
- `icon.ico`: derivação para Windows, sem suavização, com resoluções 16, 32, 48, 64, 128 e 256 px.
- React e favicon referenciam a mesma fonte; a tela inicial amplia o PNG oficial com `image-rendering: pixelated`, sem alterar seus bytes.
- Tauri continua usando os caminhos existentes em `tauri.conf.json`. Não alterar a política de empacotamento (`bundle.active: false`).
- R1: build Linux/Windows e 8 workflows passaram; proprietário confirmou a logo interna, mas o ícone externo Linux não apareceu. R2: logo oficial preservada; build e homologação física pendentes. Sem mudanças na lógica de execução ou nos saves.

## Interface R2 — aprovada em 26/12/2026

Referência visual: [Lançador Outbreak Zones ao Entardecer(1).png](https://chatgpt.com/library?file_id=libfile_819bd1be479c8191904be8e729c921d2&account_id=personal). Wallpaper isolado: [Pôr do Sol Sobre a Zona de Surto.png](https://chatgpt.com/library?file_id=libfile_a076b8b9cff48191b999a8234f17421c&account_id=personal). Export WebP 1672 × 941, SHA-256 `7da46df8de7aebf9c042c36f6d8466c4571ef18d2eac7e271d984971b3d096a9` (compressão com perdas, sem recorte/recomposição do original). Título em CSS, símbolo de risco biológico, botão vermelho Jogar, emblema na esquerda, estado local real à direita. Não mostrar versões fictícias nem indicar atualização remota inexistente. Engrenagem abre os modos e ferramentas existentes; nenhum comando funcional removido. Barra de título nativa preservada, sem controles de janela falsos.

### Linux

R2 tenta aplicar explicitamente o PNG incorporado à janela via Tauri. Para que o launcher avulso também apareça no menu de aplicativos, execute, a partir do repositório, `bash OzLauncher/scripts/register-linux-desktop.sh /caminho/para/ozlauncher`. O script registra o ícone de 64 px e a entrada desktop no XDG do usuário, sem sudo; não instala dependências nem altera saves. O caminho deve apontar ao binário estável que se deseja lançar. No GNOME/Wayland, o agrupamento no dock depende também da identidade da janela e deve ser confirmado fisicamente. Para desfazer, remova os dois arquivos registrados (entrada e PNG); não remova arquivos preexistentes do usuário. O bundle Tauri continua desativado.
