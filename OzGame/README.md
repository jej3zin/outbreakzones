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

Viewport provisório 640×360 e janela 1280×720; compatibilidade OpenGL escolhida para protótipo e hardware modesto. Sem arte de 64px, movimento, colisões, IA, chunks, multiplayer, exportação, benchmarks ou validação visual nesta entrega. A validação headless roda em Linux; Windows e hardware real continuam pendentes. GUT será avaliado após fixação de dependências; testes iniciais usam SceneTree sem plugin externo.

Issue #5. Dependência da homologação final de F03 permanece; branch independente baseada em main, usando a mesma versão candidata de Godot. CI baixa somente o binário oficial fixado e compara SHA-256 divulgado na metadata do asset GitHub, sem assinatura independente. Não publica releases.
