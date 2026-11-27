# Rede

O host é o peer 1 e também joga. TCP e serviços externos são dispensáveis. Abra UDP na porta escolhida se o firewall local bloquear a conexão. Cada intenção usa a identidade fornecida pelo transporte. Spawn e despawn são confiáveis. Movimento frequente usa mensagens ordenadas não confiáveis.

A versão 2 do protocolo acrescenta o estado de bloqueio aos inputs frequentes e envia ataque e esquiva como intenções confiáveis. Só o host altera vida, stamina, estados de combate e respawn. Os snapshots incluem esses dados e um contador de respawns para reposicionar a réplica imediatamente, inclusive se um snapshot anterior se perder. Use a mesma versão em todas as instâncias.

A versão 3 acrescenta o identificador da arma ao registro do cliente. O host o resolve pelo catálogo e replica a escolha no roster confiável. Pressionar, soltar e cancelar ataque são intenções confiáveis. O host mede a carga e calcula parry, especiais e cooldown. Host e cliente devem executar a mesma revisão do jogo.

A versão 4 replica perfis, configurações de lobby, pontuação e fases por mensagens confiáveis. O host processa eliminações, cronômetro e regras de respawn. Entradas novas ficam restritas ao lobby. Host e cliente precisam da mesma revisão.

A versão 5 recebe intenções confiáveis de pegar, soltar e arremessar. Só o host resolve posse, colisões, destruição, dano e sorteio de eventos. Objetos e armadilhas são replicados em um canal separado dos jogadores. As transições de fase enviam o estado completo e usam uma revisão de rodada para descartar snapshots antigos.

A versão 6 replica o identificador da arena no estado confiável do lobby. Cada peer monta a cena a partir do mesmo catálogo. O host usa os spawns, posições de objetos, zonas de perigo e limite de queda da arena escolhida.
