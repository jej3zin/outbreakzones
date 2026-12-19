# OzLauncher — Foundation F07

Independent Tauri 2 / Rust / React / TypeScript application. Development-only native launch contract, no HTTP server or shell plugin. No dependency on Legacy, NEXUS or network at runtime.

## Local setup
After reviewing and authorizing dependencies, install the candidate Node/Rust toolchain and native Tauri prerequisites (https://v2.tauri.app/start/prerequisites/). From OzLauncher: `npm install --package-lock-only --ignore-scripts`, `npm ci`, `npm run build`, `npm run tauri dev`. These may require network. Exact direct versions are candidates, transitive lockfiles generated in CI are not yet committed. Verify security/licences and commit lockfiles before homologation. Bundle disabled; no release or installer.

The UI shows the fixed executable path under the OS-specific Tauri app data directory: versions/foundation/OzGame (Linux) or OzGame.exe (Windows). Copy a trusted, compatible exported Godot development build with its required accompanying files into that directory only after F03 export templates are validated. On Linux set executable permission. No exported binary exists in this PR. Do not copy or run Legacy. Presence of a regular file is **not** an integrity guarantee; production launch must require signed manifest/hash verification. Local directory is a developer trust boundary, not security against another same-user process or file substitution.

## Scope and process rules
- Frontend uses only game_status, start_game, force_stop_game; no arbitrary executable path or shell arguments, only main window. Backend resolves fixed path, rejects symlinks in version subtree and canonical path outside expected location. No network API.
- One child per launcher instance guarded by mutex; polling observes exit and PID. Duplicate launch rejected. Normal exit by closing OzGame; forced termination requires explicit UI confirmation, does not guarantee save preservation. Window close blocked while child runs; no global single-instance lock, process-tree supervision or crash reattachment yet. Abrupt launcher exit may leave the game running independently. Do not call this a production installer.
- Status and errors are displayed; process stdio discarded to avoid pipe blockage (structured logs pending). No telemetry.
- Tests use a controlled test-binary child, not a real OzGame export. CI builds React and Rust on Linux/Windows; no GUI smoke or packaging until validated. Placeholder visual/icon only; no final art.
- Future tasks: signed manifest, staged install/repair, lockfiles, singleton/locking, graceful shutdown protocol, logs, SQLite settings, real Godot export integration and smoke.
- Issue #8, dependent on F03 (#4/PR #10) and F04 (#5/PR #11). Branch independent from game code; no merged dependencies claimed.

## Revisão R1 — compatibilidade Tauri e builds de teste

Os builds iniciais falharam ao compilar tauri-runtime-wry 2.9.3 com componentes transitivos mais recentes (E0046/E0053/E0277/E0308). Alinhamos Tauri/API/CLI a 2.13.0 e tauri-build a 2.8.0, conforme a matriz do [manifesto upstream](https://github.com/tauri-apps/tauri/blob/tauri-v2.13.0/Cargo.toml). Resultado ainda precisa ser confirmado em CI. O workflow agora compila em release com custom-protocol para incorporar a interface, e só após testes/build bem-sucedidos disponibiliza artefato DEV com binário, lockfiles resolvidos e SHA-256. Os lockfiles precisam ser revisados e versionados antes da homologação. Acesse Actions da PR #14 e abra o run bem-sucedido; os artefatos expiram em 14 dias. Não é release oficial, assinatura nem confirmação de execução gráfica. OzGame é distribuído separadamente; não está incluído.

## R2 — audit increment
Required non-empty executable and OzGame.pck in the same fixed directory, Unix execute bits, and rejection of linked pack. Forced stop must include a run ID from the current session; stale confirmations are rejected. Not a signature check or global process lock. See docs/FOUNDATION_AUDIT_R2.md. Existing validated R1 artifacts are unchanged; new CI results pending.

## R4 — controle de sessão e diagnóstico
Consulte [Foundation R4](../docs/FOUNDATION_AUDIT_R4.md) para limites de exclusão cooperativa, marcador persistente, logs limitados e recuperação manual. A recuperação não mata processos desconhecidos. CI e teste local pendentes.

## R8 — Foundation + World DEV

Dois modos explícitos, com diretórios fixos independentes: `versions/foundation` e `versions/world-dev` sob o diretório de dados do launcher. O backend aceita apenas o enum Foundation/World; World recebe exatamente `-- --oz-world`. Não aceita caminhos, comandos nem argumentos arbitrários. Seleção não persiste ao reiniciar. Um único processo e marcador de sessão compartilhados; não é possível trocar de modo em execução ou recuperação pendente.

Instalação manual: baixe o preview World da revisão compatível, verifique SHA256SUMS.txt e DEV-REVISION.txt na pasta extraída, crie o slot world-dev sem substituir Foundation e copie apenas o executável e OzGame.pck; no Linux mantenha permissão de execução. O launcher exibe o caminho do slot. Presença de arquivos não comprova autenticidade/integridade; ainda não há instalador, verificação criptográfica no launcher, download ou reparo automático. World DEV usa perfil de save do jogo world-dev/v1, separado da Foundation. Não misturar builds nem sobrescrever saves sem backup. GUI local e CI R8 pendentes.

## R9 — integridade World DEV

Copie os cinco arquivos do preview World verificado para o slot world-dev: executável, OzGame.pck, SHA256SUMS.txt, DEV-REVISION.txt e LEIA-ME.txt. Não gere um novo manifesto para contornar falha. O launcher exige inventário fechado de quatro entradas, valida a revisão e recalcula SHA-256 antes do spawn. O polling verifica apenas presença/caminhos; Foundation permanece compatível com sua instalação anterior. SHA-256 local detecta corrupção, não autentica o publicador; não protege contra substituição simultânea do manifesto e arquivos ou corrida por processo do mesmo usuário. A assinatura de produção continua obrigatória. CI R9 pendente.

## H07a — Shelter DEV (candidata)

Quinto modo explícito, slot fixo `versions/shelter-dev`, argumentos exclusivos `-- --oz-outbreak --oz-shelter` e save `user://shelter-play/v1` (schema 16). Os quatro slots anteriores e os marcadores compartilhados de processo continuam válidos. O Launcher não recebe caminhos ou argumentos arbitrários.

Obtenha o artefato `OzGame-SHELTER-DEV-{linux|windows}-x86_64-<revisão>` e o Launcher do mesmo run aprovado. Confira a revisão do run e os checksums. O novo preview contém seis arquivos: o executável adequado, OzGame.pck, DEV-REVISION.txt, DEV-MODE.txt, LEIA-ME.txt e SHA256SUMS.txt. Copie-os manualmente para um slot Shelter vazio; no Linux mantenha/restaure a permissão de execução. Não reutilize o preview Survival nem modifique o manifesto para forçar o início. A identidade do modo e da revisão precisa coincidir e todos os cinco payloads são verificados antes do spawn. O polling continua leve, sem hash completo. Não copiar arquivos extras, não sobrescrever slots antigos ou saves.

Hashes e identidade local não são assinatura de produção nem garantia contra substituição simultânea do pacote/manifesto. Não há reparo ou download automático nesta etapa. Windows gráfico permanece experimental. Veja [H07a e evidências](../docs/SHELTER_H07A.md); CI e homologação física da candidata ainda necessárias.
