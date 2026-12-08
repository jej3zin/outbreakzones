# PROTOCOLS — Governança de desenvolvimento

Revisão 1.0 | 07/12/2026 | Processo homologado; regras operacionais propostas para aplicá-lo.

## 1. Autoridade e rastreabilidade

O proprietário tem autoridade final sobre identidade, escopo, alterações de decisões homologadas, lançamento e ações irreversíveis. NEXUS pode propor e executar trabalho autorizado, mas não substitui homologação. A autonomia de NPCs dentro do jogo não concede autonomia de sistema operacional ao agente de desenvolvimento.

Toda mudança deve indicar issue, requisito de origem, commit/branch, riscos, testes, resultados e pendências. Evitar mudanças não relacionadas ao escopo. Não alterar documentos oficiais silenciosamente; registrar decisões e justificativa em DECISIONS.md.

## 2. Pipeline obrigatório

| Etapa | Entrada | Saída mínima |
|---|---|---|
| Planejamento | requisito e contexto | escopo, dependências, aceite, riscos e plano de teste |
| Implementação | plano aprovado/autorizado | código, assets, migrações e documentação coerentes |
| Validação | alteração executável | testes, cenários, logs e evidências reproduzíveis |
| Auditoria | evidências | revisão de segurança, integração, regressões, redundância e licenças |
| Correção | achados | correções e novos testes; repetir validação |
| Otimização | baseline mensurável | melhoria demonstrada, sem regressões |
| Homologação | critérios atendidos | aceite registrado pelo proprietário ou regra explícita delegada |
| Merge | aprovação e checks | integração sem bypass de proteções; smoke pós-merge |

Falha em qualquer etapa retorna à etapa apropriada. Não considerar otimização obrigatória como reescrita: documentar quando não há gargalo comprovado. Merge não é sinônimo de release; release exige verificação do pacote distribuído.

## 3. Git e revisão

Proposta: branch principal protegida; branches curtas `feature/oz-...`, `fix/oz-...`, `docs/oz-...`; PR pequena por escopo. Mensagens de commit descritivas. Não fazer force-push em branch compartilhada, apagar histórico, modificar tags publicadas ou publicar chaves. Separar código, arte e dependências grandes conforme necessidade; fontes de arte versionadas. CI Linux e Windows, testes, builds/export e verificação de dependências/licenças. Se uma verificação exige máquina local, marcar como pendente e enviar instrução de reprodução; nunca simular evidência.

## 4. Definição de pronto

- Requisito implementado de ponta a ponta, integrado e utilizável; sem placeholder oculto.
- Critérios de aceite demonstrados por testes e/ou playtest documentado.
- Sem regressões críticas, perda de save, bloqueio de segurança, licenças desconhecidas ou conflitos entre sistemas.
- Documentação, migrações, observabilidade e tratamento de erro atualizados.
- Performance medida para alterações críticas; limitação explicitada quando não testada.
- Revisão, homologação e pós-merge registrados.

## 5. Gestão de defeitos

Classificação proposta: P0 — perda/corrupção de dados, vulnerabilidade crítica ou jogo inoperante; P1 — bloqueio de fluxo essencial; P2 — degradação importante com alternativa; P3 — defeito menor/visual. P0/P1 bloqueiam release. P2 só pode ser aceito com justificativa e registro do proprietário para lançamento. Cada bug inclui ambiente, versão/commit, passos, esperado, observado, logs, severidade e teste de regressão. Não reduzir severidade para cumprir prazo.

## 6. Controle de mudanças e legado

Antes de recuperar o projeto antigo: cópia preservada, inventário de código, assets, licenças, ferramentas e saves. Avaliar compatibilidade, qualidade e custo; classificar reaproveitar, refatorar, substituir ou descartar. Nunca misturar código antigo com novo sem integração/teste. Remoção permanente do original exige autorização. ADR obrigatório para troca de engine, linguagem, persistência, contratos públicos ou mudança de escopo.

## 7. Release e revisão permanente

Versionar OzGame e OzLauncher independentemente por SemVer; manifesto de compatibilidade informa combinações suportadas. Tags, changelog, hashes, assinatura, artefatos e evidências por release. Validar instalação limpa, atualização, rollback e saves antes de distribuir. Após merge/release, verificar regressões, dependências, integridade e desempenho. Atualização automática de bibliotecas não deve chegar à versão pública sem CI e revisão.

## 8. Modelo de issue

```text
ID / título:
Requisito e decisão de origem:
Escopo / fora de escopo:
Dependências:
Critérios de aceitação:
Testes e benchmark:
Riscos / rollback:
Evidências (commit, ambiente, logs):
Pendências / status:
```
