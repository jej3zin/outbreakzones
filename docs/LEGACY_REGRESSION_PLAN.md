# Plano de regressões do legado e contratos da nova geração

Status: especificação de testes; nenhum resultado executado. Origem: LEGACY_AUDIT_R2.md.

| ID | Preparação e ação | Resultado esperado no novo código |
|---|---|---|
| RG01 | Criar janela com peso barricaded=1; exportar; restaurar; desmontar barricada | Nível coerente, round-trip válido, remoção autorizada |
| RG02 | Colocar barricada A; destruir; colocar B na mesma célula; salvar/carregar | Reconstrução permitida com representação de ruínas válida, ou bloqueio explícito antes de gastar recursos |
| RG03 | Avançar produção e defesa parcialmente; salvar; carregar; avançar até próximo evento | Mesmo tick de evento que execução contínua |
| RG04 | Dois acessos; reforçar segundo; importar primeiro alterado e segundo com saúde inválida para nível-base | Rejeição integral, nenhum acesso modificado |
| RG05 | Concluir projeto; salvar fila vazia; carregar; criar projeto novo | Identificador persistente não reutilizado |
| RG06 | Obter grade derivada; alterar célula da mesma grade-base; consultar novamente | Topologia atual refletida |
| RG07 | Ativar portas e barricadas com população crescente | Medir alocações e tempo de tick; invalidar apenas regiões alteradas |
| RG08 | Simular populações em cenários equivalentes e variados, próximas e distantes | Medir p50/p95 de tick, rotas, memória e decisões; preservar comportamento |
| RG09 | Simular dia com frames regulares e atrasados, pausa e retomada | Política temporal documentada, 24h em 1800 s de gameplay normal |
| RG10 | Enfileirar duas revisões de save e inverter conclusão; interromper gravação | Última revisão confirmada preservada; recuperação sem sobrescrever dados novos |
| RG11 | Injetar falha de armazenamento e corrupção em etapas de commit | Último save válido recuperável; falha explícita |
| RG12 | Torre sem atirador/munição; produção sem trabalhador/insumos | Nenhuma ação automática sem requisitos; tarefas retomam após abastecimento |
| RG13 | Peso com chave inválida, soma infinita, acesso fora dos limites | Rejeição antes de modificar mapa |
| RG14 | Criar/destruir repetidamente pares infectado–barricada | Timers de entidades removidas não permanecem; memória estabiliza |

## Baseline local legado (Linux)
Executar manualmente em checkout isolado; requer Node/npm e rede para dependências ainda não presentes. Não executar launcher, scripts de release nem instaladores antigos. Não apontar para saves reais. Antes de executar código de terceiros, revisar scripts e dependências.

```bash
git clone --branch legacy/original --single-branch https://github.com/jej3zin/outbreakzones.git OZ-legacy-audit
cd OZ-legacy-audit
git rev-parse HEAD
node --version
npm --version
npm ci --ignore-scripts
npm test
npm run lint
npm run build
```

Se a instalação sem scripts exigir build de dependência, revisar o script necessário antes de autorizá-lo. Registrar saída e exit code por comando; não continuar assumindo sucesso após falha. Testes Rust/Tauri exigem revisão própria, toolchain e dependências nativas. Benchmarks devem registrar hardware, versões e parâmetros, e não substituir teste funcional.

## Evidência exigida
Commit exato, ambiente, cenário, resultado esperado/observado, código de saída, log e conclusão. Qualquer divergência recebe issue ou registro de migração. NEXUS poderá automatizar estas etapas quando disponível no PC, mediante suas permissões e ambiente isolado.
