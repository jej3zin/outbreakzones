# Shelter H06d — Agricultura jogável e persistência

## Escopo
- Perfil opt-in existente `--oz-outbreak --oz-shelter`. Uma única autoridade de agricultura criada pela sessão e anexada à simulação; sincronização de identidade e relógio. A manutenção diária ocorre primeiro, depois o cultivo e o intervalo energético. Sem segundo relógio ou avanço extra.
- No térreo, cursor sobre o terreno: J plantar, K regar, M colher. Comandos enfileirados e revalidados após a amostra física autorizada. Plantio e irrigação debitam estoque da base; colheita credita exatamente 3 alimentos somente quando madura e quando há capacidade. O HUD informa comandos, crescimento e umidade; desenho pixel-style simples, sem colisão, com indicadores de maturidade e água.
- Construção e restauração de estruturas vetam parcelas ocupadas; referência fraca evita ciclo de referências. Maturação, irrigação, colheita/remoção e restauração atualizam a projeção por revisão derivada, sem persistir dados de apresentação. A visualização desaparece no andar superior.
- Schema 10 encapsula toda a estrutura schema 9 e registros de parcelas fixos, limitados, ordenados e validados; SHA-256, geração imutável e migração dos schemas 5–9 sem criar cultivos fictícios. F5/F9 no mesmo diretório Shelter; escritor antigo recusa downgrade, recuperação mantém gerações anteriores. Carregamento candidato não modifica a cena até validação.
- Balanceamento DEV H06c preservado: alimento é proxy de material vegetal, não catálogo dedicado de sementes; temperatura, irrigação, colheita e limite de parcelas ainda não constituem balanceamento final. A agricultura não simula trabalho de NPCs nem física de água.

## Evidência
- Godot 4.8 headless, snapshot da base verificado por hashes dos arquivos alterados: 59 suítes executadas. 58 suítes integrais aprovadas (85.326 verificações), 2.035 verificações sem falhas no recorte Shelter + Survival Session/Scene + Outbreak Simulation (26 suítes). Duas novas suítes: 57 + 23 verificações.
- A suíte de texturas de loot (22 verificações) apresenta sete falhas de dimensão tanto na cópia-base H06c quanto na H06d. Os sete PNGs originais não estavam disponíveis na cópia local e foram substituídos temporariamente; nenhuma imagem/asset do repositório foi alterada. CI Godot 4.7.2 deve confirmar com os originais. Não se considera o teste gráfico nativo homologado.
- Exercícios: ticks reais de meia-noite, maturidade, guarda de construção antes/depois de colheita, capacidade, crédito único, restauração candidata, corrupção de campos, recuperação de geração, compatibilidade de cinco versões legadas, HUD sem sobreposição, projeção sem collider, F5/F9, morte e regressão de energia. No headless, os testes comprovam a captura de cursor pelo handler real e usam amostra determinística para executar a célula pretendida (mouse físico não disponível).
- Sem alteração da main, tags ou releases. A homologação física/visual com RTX 2050 continua pendente.

## Próximo passo
Confirmar os dois fluxos da CI oficial; posteriormente migrar o catálogo de sementes e evoluir a agricultura sem afetar os saves anteriores.
