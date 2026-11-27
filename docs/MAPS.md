# Mapas

O host escolhe a arena no lobby. A prévia e a escolha são replicadas. Cada ArenaData declara a cena, os modos compatíveis, a lotação recomendada, oito pontos de spawn, posições de objetos e seu perfil de caos.

| Arena | Blockout e mecânica disponível |
|---|---|
| Pátio | Arena de referência com móveis KayKit, espinhos e chamas. |
| A Taverna | Salão com mesas, balcão e bancos. A maior densidade de cadeiras e barris favorece arremessos. |
| O Castelo | Pátio de pedra com passagens estreitas. **E** junto da alavanca aciona uma área de espinhos com aviso. |
| O Vilarejo | Ruas de mercado e barracas. Barris quebrados iniciam chamas que podem incendiar outros barris próximos. |
| O Coliseu | Arena circular aberta. Os perigos se alternam entre o anel e o centro. |
| A Forja | Plataformas e pontes sobre lava. Cair elimina o jogador. Em FFA, um empurrão recente dá o ponto ao atacante. |

As mesas e barracas têm colisores estáticos. Cadeiras e barris usam corpos rígidos simulados pelo host. O Chaos Level ajusta a quantidade de objetos e a frequência dos eventos por arena. Desligar eventos também desativa a alavanca e as chamas em cadeia. A lava continua sendo um limite do cenário.

Portões móveis, plataformas que desabam, martelos mecânicos e redução da área segura ficam para iterações posteriores.
