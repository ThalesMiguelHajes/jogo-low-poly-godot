# Movimentação

WASD acelera o vetor horizontal inteiro. A diagonal respeita a mesma velocidade e aceleração de uma direção reta. A aceleração padrão é 43 m/s², a frenagem é 52 m/s² e reversões aproximam-se de 72 m/s². A velocidade máxima continua em 5,5 m/s antes dos modificadores de arma.

A preparação de um golpe permite passos curtos e a recuperação devolve o controle gradualmente. A janela ativa mantém as travas da arma. O host aceita uma esquiva pedida até 130 ms antes de terminar a recuperação ou o cooldown. Quando a esquiva começa, ela ainda exige stamina e respeita as colisões.

A velocidade dos passos acompanha o deslocamento. O cliente interpola os jogadores a cada quadro e recebe seus estados 30 vezes por segundo. A simulação, as colisões e o resultado das esquivas continuam no host.

## Referências

- O código público de Celeste diferencia aceleração e redução do excesso de velocidade, com valores separados para o dash. [Player.cs](https://raw.githubusercontent.com/NoelFB/Celeste/master/Source/Player/Player.cs)
- O artigo sobre Celeste e TowerFall separa o controle de velocidade das rotinas de colisão. [Celeste & TowerFall Physics](https://www.mattmakesgames.com/articles/celeste_and_towerfall_physics/index.html)
- A documentação explica como suavizar a apresentação entre ticks de física. [Godot](https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/physics_interpolation_introduction.html)
