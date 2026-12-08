# Toolchain da Foundation — proposta F03

Versões-base escolhidas em 08/12/2026 e confirmadas em fontes oficiais: Godot 4.7.2 stable (GDScript, templates da mesma versão), Node 24.23.0 LTS, Rust 1.100.1. Tauri 2 permanece requisito; versões exatas das bibliotecas, npm e CLI serão congeladas com os lockfiles dos projetos. Não usar Godot 4.8 RC na baseline.

## Pré-flight local

```bash
python3 scripts/check_toolchain.py
```

Windows: `py -3 scripts/check_toolchain.py --godot CAMINHO_DO_EXECUTAVEL` (usar caminho real).
O diagnóstico consulta executáveis existentes, compara Godot/Node/Rust com toolchain.json e retorna JSON/exit code. Não instala, atualiza ou baixa nada. Não verifica templates, bibliotecas nativas, integridade criptográfica de binários ou builds. Rustup pode tentar baixar uma toolchain se configurado para isso; execute somente com a toolchain já instalada ou ambiente offline. As versões candidatas ainda exigem homologação em Linux e Windows, incluindo WebKitGTK no Linux e toolchain MSVC/WebView2 no Windows.

## Aceite
- Verificar checksums e origem dos binários e templates oficiais antes de instalar.
- Registrar versões reais, instalar somente com autorização.
- Criar lockfiles quando os projetos existirem, verificar CVEs/licenças.
- Executar smoke de exportação e build em Linux e Windows; registrar evidências.
- Nenhuma dependência nova é instalada nesta PR. Testes unitários verificam apenas a lógica do diagnóstico com mocks.

## Estado pós-merge
PR #1 integrada em main em 3335910a467f02ed59977e8b3873f869536fa481, com os dois checks estruturais aprovados. Snapshot Legacy verificado após merge. Proteção de main e deploy externo seguem pendentes de confirmação administrativa. F01/F02 continuam abertas; F03 em andamento.
