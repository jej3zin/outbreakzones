# Auditoria do legado — R2: regras, invariantes e regressões

Base imutável: 3f83883fbc424bc16f98b42fa56785f2411ebfff. Escopo: inspeção estática aprofundada de construção, navegação, IA, simulação e persistência; leitura de nomes e cobertura aparente de testes correspondentes. Não houve execução dos testes nem revisão integral de todos os arquivos. As referências abaixo são linhas do snapshot original, relativo a Legacy/. Não são correções já aplicadas.

## Defeitos demonstráveis por inspeção

| ID | Severidade proposta | Evidência e reprodução lógica | Contrato novo |
|---|---|---|---|
| OZ-L01 | Alta | BuildingSystem.ts:44–48, 93–105, 180–198, 246–254. O sorteio padrão de janelas permite estado barricaded. O construtor mantém currentBarricadeLevel=0; removeBarricade rejeita esse estado e exportState registra combinação que restoreState rejeita. | Estado inicial, exportação e importação devem satisfazer o mesmo invariante: barricaded implica nível 1. |
| OZ-L02 | Alta | DeployableStructureSystem.ts:125–147, 150–158, 250–289. Destruir uma estrutura deixa registro na lista; place permite nova estrutura na mesma célula se a anterior estiver destruída. exportState inclui ambas; restoreState rejeita duas células iguais, sem excluir ruínas. | Ruínas e estruturas ativas devem ter representação coerente; permitir reconstrução e round-trip ou exigir limpeza prévia. |
| OZ-L03 | Alta | DeployableStructureSystem.ts:78–85, 193–219, 223–244, 250–295. Exportação omite productionTimer, cooldown e temporizadores de dano de barricadas; restauração inicializa intervalos e limpa timers. Carregar muda o instante da próxima produção/ação. | Persistir fase temporal e eventos pendentes ou representar por tick absoluto; não perder progresso ao salvar. |
| OZ-L04 | Alta | BuildingSystem.ts:256–297, 200–212. Validação preliminar calcula máximo a partir de access.maxHealth atual e aplica novamente reforços do snapshot; validação individual usa baseMaxHealth. Se o segundo acesso já foi reforçado, o pré-check pode aceitar saúde acima do máximo restaurado; primeiro acesso é alterado antes de a segunda restauração lançar erro. | Validar todo snapshot com máximo derivado da base e só publicar estado quando todas as entidades forem válidas. |
| OZ-L05 | Média | BuildingMaintenanceSystem.ts:24–28, 47, 62–67, 78–107. nextJobId não é persistido; restauração deriva ID de trabalhos ativos. Fila vazia volta a ID 1 mesmo após jobs concluídos. É aceitável somente se IDs forem estritamente locais e descartáveis. | IDs de projetos persistentes devem ser monotônicos ou globalmente únicos para trilha de auditoria. |
| OZ-L06 | Média | DeployableStructureSystem.ts:176–186; GridMap.ts:40–46. Cache depende da identidade do GridMap, mas o objeto pode sofrer mutação por setBlocked. Reutilizar a mesma instância após alteração externa pode retornar clone obsoleto. | Versionar topologia e invalidar cache em mudanças de portas, muros, portões e chunks. |

## Riscos adicionais e decisões de arquitetura (não medidos)

- OZ-L07: Simulation.ts:423–468, BuildingSystem.ts:299–305, GridMap.ts:48–56. Cada passo pode clonar grades de vários tipos de atores; DeployableStructureSystem recebe nova identidade de grade e não reaproveita cache. Pathfinder.ts:101–118 guarda workspaces por identidade e inicializa arrays completos. Medir alocações, tempo por tick e GC; implementar revisões de topologia, regiões e orçamento de rotas.
- OZ-L08: Civilian.ts:115–118, 147–259 e Infected.ts:205–244, 300, 439–496. Seleção, ordenação, alcance, busca de rotas e percepção podem crescer com a população; há benchmarks antigos, mas nenhum resultado atual. Usar índices espaciais, filas de decisão e atualização por relevância.
- OZ-L09: Simulation.ts:397–418 descarta tempo acumulado ao alcançar limite de passos. Bom para evitar espiral de atraso, mas relógio mundial de 30 min não deve avançar de maneira dependente de FPS. Definir política explícita de atraso, pausa e recuperação; não confundir tempo de gameplay com tempo de parede.
- OZ-L10: GamePersistence.ts:34–57, 70–107, 132–149. Escritas HTTP assíncronas não mostram controle de geração/ordenação nesses fluxos; testar requisições concorrentes e encerramento, respostas fora de ordem, indisponibilidade e sobrescrita de saves. Migrar para persistência nativa com revisão monotônica.
- OZ-L11: SaveBackup.ts:62–81 admite falha no rollback do localStorage. Preservar conceitos de rotação e validação, não prometer atomicidade desse mecanismo. Rust save_recovery.rs oferece recuperação e validação; testar durabilidade em queda de energia, concorrência e arquivos corrompidos; verificar fsync e commits atômicos no novo design.
- OZ-L12: DeployableStructureSystem.ts:196–219 gera recursos e dispara sem operador explícito; incompatível com comunidades e trabalho real homologados. Isso é divergência de design, não bug do RTS anterior.
- OZ-L13: BuildingSystem.ts:59–69 filtra pesos numéricos, mas não verifica lista de chaves no runtime nem soma finita; validar dados externos, rejeitar estados desconhecidos e pesos não finitos. toCells pode produzir lista vazia para acesso inteiramente fora do mapa; decidir rejeição explícita na nova geometria.
- OZ-L14: DeployableStructureSystem.ts:223–244 não remove timers de pares que deixam de ser visitados por morte, destruição ou desmontagem. Testar retenção de memória em sessões longas; limpar entradas por ciclo de vida de entidade.

## Cobertura existente inspecionada (nomes de casos; execução pendente)
- BuildingMaintenanceSystem.test.ts: 14 casos; inclui custo, reembolso, limite de reparo e estado quebrado.
- BuildingSystem.test.ts: 14 casos; inclui seed, portas, janelas, chaves, navegação e estado inválido.
- DeployableStructureSystem.test.ts: 8 casos; inclui recursos, estruturas destruídas, colocação e desmontagem.
- Pathfinder.test.ts: 16 casos; inclui diagonal, obstáculos, alcance e isolamento de workspace.
- Infected.test.ts: 17 casos; inclui visão, som, patrulha, alvos humanos e estruturas.
- Civilian.test.ts: 10 casos; inclui fuga, stamina, escolta e incapacitação.
- Simulation.test.ts: 43 casos; inclui timestep, pausa, ondas, conversão única e missões.
- SaveBackup.test.ts: 6 casos; inclui rotação e rollback.
Total de declarações it/test observadas nesses oito arquivos: 128. Não representa contagem de testes aprovados.

## Plano de regressões
Consultar LEGACY_REGRESSION_PLAN.md. Cada cenário deve primeiro ser reproduzido no checkout isolado quando aplicável; depois convertido em contrato da nova implementação. Não modificar Legacy/ para mascarar falhas. Implementações e testes novos ficam em OzGame/OzTests/OzLauncher conforme responsabilidade.

## Gate para migração
1. Confirmar baseline legado com versões de dependências e logs.
2. Reproduzir OZ-L01 a OZ-L06 e registrar resultado; medir riscos de custo e persistência em ambiente autorizado.
3. Criar testes novos de invariantes e contratos antes da porta funcional.
4. Aprovar conversão de recursos e licenças separadamente.
5. Não considerar R2 homologação do jogo, nem alterar main ou publicar versões.
