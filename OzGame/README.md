# OzGame — Foundation core

Primeira implementação mínima de OzGame em Godot 4.7.2 stable. Não depende de OzLauncher, NEXUS ou Legacy. Cena de diagnóstico com relógio, não cenário artístico homologado.

## Execução local (Godot já instalado)
```bash
godot --path OzGame
godot --headless --path OzGame --editor --import
godot --headless --path OzGame --script res://tests/test_world_clock.gd
godot --headless --path OzGame --quit-after 10
```

## Contrato
60 ticks de física por segundo de gameplay, 108000 ticks por dia; 24 horas = 30 minutos reais de gameplay normal. Pausa não avança o domínio. O relógio usa contadores inteiros; exibe horas e minutos e possui snapshot validado atomicamente. Snapshot é contrato em memória, não salvamento em disco. O relógio não recupera tempo de parede perdido por sobrecarga, suspensão ou fechamento do aplicativo; a política para simulação distante e recuperação será especificada na fase World. O estado de pausa é controle de sessão, não dado persistido.

Viewport provisório 640×360 e janela 1280×720; compatibilidade OpenGL escolhida para protótipo e hardware modesto. Sem IA, chunks, multiplayer, exportação, benchmarks ou validação visual nesta entrega. A validação headless roda em Linux; Windows e hardware real continuam pendentes. GUT será avaliado após fixação de dependências; testes iniciais usam SceneTree sem plugin externo.

Issue #5. Dependência da homologação final de F03 permanece; branch independente baseada em main, usando a mesma versão candidata de Godot. CI baixa somente o binário oficial fixado e compara SHA-256 divulgado na metadata do asset GitHub, sem assinatura independente. Não publica releases.

## F05 — Movimento (incremento em revisão)
Arena de teste com quatro limites, obstáculo sólido e CharacterBody2D. WASD físico, oito direções sem ganho diagonal; Shift acelera, Ctrl reduz velocidade e tem prioridade. Velocidades provisórias: 110/170/65 px/s. Stamina, altura da postura, animações, esquiva e demais controles não implementados. Remapeamento em memória pelo contrato core/movement_bindings.gd, com rejeição de duplicatas entre os seis controles; interface de configuração e persistência ainda pendentes. Geometria é placeholder, não arte homologada. Teste automatizado: `godot --headless --fixed-fps 60 --path OzGame --script res://tests/test_movement.gd`. Nenhum dado do Legacy é importado. Issue #6.

## F06 — Câmera e profundidade (incremento em revisão)
Câmera filha do personagem, com limites da arena, zoom por roda de mouse em níveis inteiros 1×/2×/3×; renderização viewport de 640×360 com escala inteira, sem suavização de texturas. Sprites SVG de teste de 64×64 com formas alinhadas à grade, pivot nos pés, ordenação Y entre personagem e prop no mesmo plano. Transparência de prop alto quando o personagem está atrás, sem alterar colisão. Assets originais simples criados no código para validar contratos, não arte final nem importação do legado. Ainda não há animações em oito direções, pisos, oclusão de telhados, câmera de mapa por chunks, testes gráficos em monitor ou benchmark. O viewport e níveis de zoom são candidatos sujeitos a homologação visual. Teste: `godot --headless --fixed-fps 60 --path OzGame --script res://tests/test_camera_depth.gd`. Issue #7.
