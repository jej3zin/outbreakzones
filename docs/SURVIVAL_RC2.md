# OZ 0.4.0 Survival RC2 — revisão de hot path (16/12/2026)

RC1 #84 head 40552be6f382b120cc55b28b642d3c179cbac53c: core, Foundation e preflight PASS; job export-world e windows-headless da run 49815144819 PASS na consulta, ciclos launcher e demais workflows em execução. Não confundir com homologação total.

RC2 remove três snapshots temporários da checagem de alinhamento por chamada, conservando cursor, autoridade de HP, estado do player e todos os gates. Cache climático derivado por slot absoluto e seed; mesmos valores do modelo puro, sem persistir cache; restore invalida slot. Sem alteração de formato, taxas, HUD, controle, morte ou perfil. Testes de igualdade de estado por tick com amostragem direta, troca de seed, mudança de slot, meia-noite, virada de ano, pausa, restore e dano não observado. Microbenchmark informativo de 12000 ticks: compara cache climático com amostragem direta no mesmo código RC2; não é comparação integral RC1/RC2 nem FPS. Ganhos numéricos não declarados antes de medição. Não criar tag ou merge antes de CI e aceite.

Pendências: CI integral RC1/RC2, auditoria de ameaça/movimento e comandos, frame pacing/RAM na RTX2050, launcher Survival dedicado, homologação local e distribuição. RC2 é candidata DEV, não release pública.
