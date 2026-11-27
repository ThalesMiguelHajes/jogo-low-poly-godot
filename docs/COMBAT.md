# Combate

O host executa a preparação, a janela ativa e a recuperação da arma equipada. O primeiro quadro de preparação trava a direção do golpe. Na janela ativa, a Area3D do ataque busca hurtboxes na sua área de efeito e verifica a linha de visão contra a arena. Cada alvo pode ser atingido uma vez por golpe. A recuperação bloqueia novos ataques e esquivas até terminar.

O bloqueio direcional reduz dano e consome stamina. Esgotar a stamina provoca quebra de guarda e atordoamento. A esquiva consome stamina, usa a direção de movimento ou mira e tem cooldown e invulnerabilidade parcial. O knockback usa o movimento com colisão do CharacterBody3D. Após morrer, o personagem reaparece no ponto do seu slot de entrada com vida e stamina cheias.

Os valores ficam no Resource da arma equipada. O machado usa cortes laterais como a espada. Seu alcance frontal é de 2,20 m no ataque normal e 2,40 m no carregado. O custo é de 32 e 46 pontos de stamina, respectivamente. **Q** ativa o Giro do Machado, que acerta ao redor em um raio de 2,40 m e gasta 60 de stamina.

## Animações e feedback

A arma acompanha o encaixe da mão do rig KayKit. Cada AttackData define `animation`, `motion`, `contact_pose` e `finish_pose`. Os dois últimos valores são frações do clipe e delimitam as poses mostradas na janela ativa do host. Ajuste esses valores no Resource de cada arma para refinar o encaixe entre a pose, a silhueta do golpe e o rastro. Os tempos de acerto continuam em `windup`, `active` e `recovery`.

Golpes normais, carregados e especiais têm rastros distintos. Acertos, bloqueios e aparos produzem faíscas. Com um objeto na mão, o clique esquerdo arremessa e o direito solta. Ataques de arma, especiais e bloqueio ficam indisponíveis enquanto o objeto estiver na mão.

A esquiva deixa duas linhas azuladas ao longo do deslocamento. O rastro se apaga em até 0,22 s após o último ponto. Cada instância desenha o efeito com as posições já sincronizadas da esquiva.

## Combo da lança

Três cliques soltos no ritmo encadeiam estocada, varrida lateral de 200° e giro de 360°. Os golpes gastam 16, 18 e 25 de stamina. O HUD mostra o próximo golpe quando a janela abre. O host aceita um clique nos últimos 160 ms da recuperação ou até 280 ms após ela. Um clique adiantado dentro dessa janela aguarda o fim da recuperação.

O combo funciona mesmo se o golpe anterior errar. Perder a janela, usar um carregado ou especial, bloquear, esquivar ou ser atordoado encerra a sequência. Segurar o botão ainda prepara um ataque carregado. **Q** continua sendo a estocada com avanço.
