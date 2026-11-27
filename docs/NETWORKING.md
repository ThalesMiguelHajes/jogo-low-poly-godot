# Rede

O host é o peer 1 e também joga. TCP e serviços externos são dispensáveis. Abra UDP na porta escolhida se o firewall local bloquear a conexão. Cada intenção usa a identidade fornecida pelo transporte. Spawn e despawn são confiáveis. Movimento frequente usa mensagens ordenadas não confiáveis.

A versão 2 do protocolo acrescenta o estado de bloqueio aos inputs frequentes e envia ataque e esquiva como intenções confiáveis. Só o host altera vida, stamina, estados de combate e respawn. Os snapshots incluem esses dados e um contador de respawns para reposicionar a réplica imediatamente, inclusive se um snapshot anterior se perder. Use a mesma versão em todas as instâncias.
