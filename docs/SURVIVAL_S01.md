# Survival 0.4.0 — recorte incremental S01 (16/12/2026)

Base main cb7c3ab14b10146a4236900176461cb9f8957d81, Outbreak 0.3.0 homologada e integrada. CI pós-merge ainda em conclusão na primeira inspeção; sem publicação assinada. GDD §5, §9, TDD §3, OZ-D08/OZ-D12 e ROADMAP. Backlog de frame pacing #74 preservado.

## Sequência proposta
S01 catálogo e inventário; S02 recipientes e coleta com propriedade/acesso; S03 necessidades e relógio; S04 ferimentos/tratamento com saúde autoritativa existente; S05 equipamento e atalhos; S06 crafting atômico por receitas; S07 persistência e interface, preview opt-in separado; S08 regressões, desempenho, aceite. Dependências serão refinadas por evidência. Não alterar regras homologadas nem balanceamento definitivo sem aprovação.

## S01 implementado
Catálogo de sete IDs estáveis DEV; massa/volume inteiros, limites provisórios por item. Inventário configurado uma vez, contagem agregada (não objetos individuais), capacidade massa/volume independente, transação de deltas limitada e atômica, transferência entre duas instâncias com validação prévia dos dois lados, snapshot schema 1 isolado e restore estrito com mesma capacidade. Nenhuma dependência nova, UI, loot automático, durabilidade, dimensões, temperatura, crafting real ou save em disco. Não conectado à cena Outbreak: não altera saves schema 3, saúde, relógio, combate ou comportamento do binário homologado. API apply é primitiva interna de domínio, não comando público de criação de recursos; camada S02/S06 deve validar propriedade, fontes, receitas e acesso antes de chamar. Modelo assume execução single-threaded sem callbacks durante commit. Catálogo e números de capacidade são propostas DEV, não balanceamento aprovado.

Aceite S01: rejeitar quantidades/tipos/IDs/capacidades inválidos, débito impossível, excesso de volume ou massa, snapshot inválido/futuro, aliases; conservação sob transferência, nenhuma mutação parcial, regressões Foundation/World/Outbreak. Core CI inclui teste obrigatório na branch survival e PR main. Nenhum merge, release, tag ou alteração de versão 0.3.0 nesta etapa.
