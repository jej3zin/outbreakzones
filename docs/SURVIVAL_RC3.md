# OZ 0.4.0 Survival RC3 — integração do launcher (16/12/2026)

Base RC2 #85 30a195ab435d8d397a050294d207c3c41aac5d3a. Core job 153485765043 PASS: 307 verificações adicionais, zero falhas; total 4490 verificações Survival. Microbenchmark de 12000 ticks no mesmo código RC2: cache 156553 us, amostragem direta 173955 us, redução de 10,0% do tempo neste teste isolado. Não é ganho de FPS geral. RC1 export-world, windows-headless e lifecycle Linux PASS; lifecycle Windows em execução na consulta.

RC3 adiciona GameMode::Survival no Rust e seletor Survival DEV no React, slot fixo versions/survival-dev, argumentos fixos -- --oz-outbreak --oz-survival, mesmo verificador SHA256 e guarda compartilhada. Mantém paths Foundation/World/Outbreak e versão de metadados. Nenhuma instalação, download ou migração automática. Saves do jogo permanecem em user://survival-play/v1. Foundation recusa --oz-survival sem --oz-outbreak ou com benchmark legado, em vez de iniciar outro modo silenciosamente.

Testes Rust cobrem slot separado, argumentos, falta de arquivos, adulteração e bloqueio durante execução/recuperação. Gate nativo integrado Linux/Windows testa os quatro modos por execução real, com perfis temporários. Não considerar aprovado antes do CI. Instruções DEV atualizadas; artefatos devem ser da revisão exata, sem sobrescrever slots existentes.

Pendências: CI completo RC3, revisão de ameaças/movimento e UX, teste gráfico no EndeavourOS RTX2050, distribuição/licenças/assinatura. Sem merge, versão, tag ou publicação.
