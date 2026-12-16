# OZ 0.4.0 Survival RC4 — auditoria funcional (16/12/2026)

Base RC3 #86 952f37ca4a1dc6c5c1d713dc3e9a9371d7aac30a: core, preflight, estrutura e inventário de licenças PASS na consulta; export e launcher ainda em execução. RC1 preview nativo e launcher PASS. Não equivale a autorização de distribuição.

Correções: (1) perda do gate sprint cancela esquiva ainda ativa sem apagar cooldown; reset elimina atividade antiga; (2) detecção de ameaça usa chunk do player atualizado antes do scheduler, mantendo limite de atores ativos; (3) F5 em Survival passa pelo tick normal antes de gravar, evitando omitir a atividade daquele tick; morte impede publicação; comportamento legado mantido. Feedback de esquiva diferencia condição física e recarga.

Regressões adicionais: F5 enfileirado com exatamente um tick e checkpoint coerente, sono real em abrigo superior, bloqueio de comandos/ataque/esquiva, despertar por infectado no mesmo piso, ataque da IA com HP e sangramento consistentes, cancelamento de esquiva e reset. Testes adicionados à suite de cena existente; exigem novo CI.

Homologação local: baixar artefatos DEV da revisão exata somente após jobs nativos, confirmar SHA256SUMS/DEV-REVISION e rodar em XDG isolado no EndeavourOS RTX2050. Validar quatro modos do launcher, FHD/60 FPS, G/1/2/3/H, F5/F9 e morte. Medir frame pacing, RAM e VRAM; não atribuir ganhos de cache ao FPS. Ainda há limitações DEV: fontes fixas, HUD textual, umidade transitória, balanceamento e ausência de migração automática. Não alterar tags, versão, main ou publicar antes do aceite.
