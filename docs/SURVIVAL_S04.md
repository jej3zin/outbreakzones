# Survival S04 — ferimentos (16/12/2026)

Base S03 881afc202dcf0518bcca8edc87797918b6862e84, workflow core da PR concluído com sucesso na consulta. S04 isolada, sem alteração de versão ou save Outbreak.

- HP autoritativo permanece no civilian_registry. observe_hit registra somente perda real de HP já aplicada, no cursor atual, sem reaplicar dano. A integração chama sync antes das ações e observe_hit imediatamente após dano não letal confirmado; sem outras fontes de cura/HP nesta etapa.
- Carga de ferimento agregada em ticks (600 por HP perdido, limitada a 60000); leve 1..5999, moderada 6000..14999, grave a partir de 15000. Sangramento 1/2/3 unidades por tick, 600 unidades por HP; fração persistida; dano letal encerra no primeiro tick fatal. Sem avanço em pausa, retrocesso ou lote >1 dia.
- Bandagem instantânea DEV, apenas jogador vivo e relógio sincronizado, debita uma unidade real da mochila vinculada. Interrompe sangramento e limpa fração. Recuperação da carga exige repouso sem sangramento, movimento interrompe; nova lesão pode reabrir sangramento. Não restaura HP automaticamente. Sem tratamento temporizado, infecção de ferida, dor localizada ou crafting neste recorte.
- Grave bloqueia sprint via consulta adicional a combinar com Needs.can_sprint; HUD/movimento/combat runtime ainda não integrados.
- Snapshot schema 1: cursor, owner, HP observado (apenas testemunha da autoridade), carga, nível de sangramento, resto. Restore único em instância nova, vivo, com clock/registry/pack já restaurados e validados; checkpoint composto (inclusive morte) pendente S07. Snapshot de morte é diagnóstico, não restore independente.
- Testes de dano real, níveis, fração, pausa, consumo e conservação, recuperação, restauração, equivalência de lote e morte, CI obrigatório. Taxas DEV provisórias. Não realizar merge ou publicar antes da validação.
