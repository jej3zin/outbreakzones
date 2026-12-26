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
- React e favicon referenciam a mesma fonte; cabeçalho exibe 64 × 64 com `image-rendering: pixelated`. A imagem tem alternativa vazia porque o nome ao lado já identifica o aplicativo.
- Tauri continua usando os caminhos existentes em `tauri.conf.json`. Não alterar a política de empacotamento (`bundle.active: false`).
- Arte aprovada; build e homologação física no Linux pendentes, Windows sujeito a validação de build em ambiente apropriado. Sem mudanças na lógica de execução ou nos saves.
