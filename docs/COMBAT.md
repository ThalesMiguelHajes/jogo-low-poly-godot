# Combate

O host executa a preparação, a janela ativa e a recuperação da arma equipada. O primeiro quadro de preparação trava a direção do golpe. Na janela ativa, a Area3D do ataque busca hurtboxes na sua área de efeito e verifica a linha de visão contra a arena. Cada alvo pode ser atingido uma vez por golpe. A recuperação bloqueia novos ataques e esquivas até terminar.

O bloqueio direcional reduz dano e consome stamina. Esgotar a stamina provoca quebra de guarda e atordoamento. A esquiva consome stamina, usa a direção de movimento ou mira e tem cooldown e invulnerabilidade parcial. O knockback usa o movimento com colisão do CharacterBody3D. Após morrer, o personagem reaparece no ponto do seu slot de entrada com vida e stamina cheias.

Os valores ficam no Resource da arma equipada. Ataques carregados, parry e habilidades especiais estão no escopo da fase 03.
