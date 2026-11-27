# Rede

O host é o peer 1 e também joga. TCP e serviços externos são dispensáveis. Abra UDP na porta escolhida se o firewall local bloquear a conexão. Cada intenção usa a identidade fornecida pelo transporte. Spawn e despawn são confiáveis. Movimento frequente usa mensagens ordenadas não confiáveis.

A versão 2 do protocolo acrescenta o estado de bloqueio aos inputs frequentes e envia ataque e esquiva como intenções confiáveis. Só o host altera vida, stamina, estados de combate e respawn. Os snapshots incluem esses dados e um contador de respawns para reposicionar a réplica imediatamente, inclusive se um snapshot anterior se perder. Use a mesma versão em todas as instâncias.

A versão 3 acrescenta o identificador da arma ao registro do cliente. O host o resolve pelo catálogo e replica a escolha no roster confiável. Pressionar, soltar e cancelar ataque são intenções confiáveis. O host mede a carga e calcula parry, especiais e cooldown. Host e cliente devem executar a mesma revisão do jogo.

A versão 4 replica perfis, configurações de lobby, pontuação e fases por mensagens confiáveis. O host processa eliminações, cronômetro e regras de respawn. Entradas novas ficam restritas ao lobby. Host e cliente precisam da mesma revisão.

A versão 5 recebe intenções confiáveis de pegar, soltar e arremessar. Só o host resolve posse, colisões, destruição, dano e sorteio de eventos. Objetos e armadilhas são replicados em um canal separado dos jogadores. As transições de fase enviam o estado completo e usam uma revisão de rodada para descartar snapshots antigos.

A versão 6 replica o identificador da arena no estado confiável do lobby. Cada peer monta a cena a partir do mesmo catálogo. O host usa os spawns, posições de objetos, zonas de perigo e limite de queda da arena escolhida.

## Dois computadores na mesma rede

Atualize os dois computadores para o mesmo commit. No host, clique em **Criar partida**. No cliente, digite o IPv4 exibido no lobby do host e a mesma porta UDP. Se houver vários endereços no lobby, escolha o do Wi-Fi ou Ethernet que conecta os dois computadores. No Windows, `ipconfig` mostra o IPv4 por adaptador. Use `127.0.0.1` somente para duas instâncias no mesmo computador.

Se houver timeout, permita a entrada da porta UDP escolhida no firewall do host para a rede local. No Windows, use o perfil **Privado** para uma rede doméstica de confiança. Se o firewall estiver liberado e a conexão continuar falhando, verifique se algum computador está numa rede de convidados ou se o roteador está isolando os dispositivos.

A versão 7 acrescenta preferência de equipe ao perfil e replica placar de equipe, dono da colina e estado das bandeiras. O host calcula esses objetivos por proximidade e estado dos jogadores. Os clientes desenham os marcadores e o HUD a partir do estado enviado pelo host.

A versão 8 envia os apertos e solturas de ataque e defesa como intenções confiáveis. O host encaminha esses inputs para combate ou interação conforme a posse do objeto. Os snapshots incluem variante e tempo da animação, feedback de impacto e o tipo de soltura do objeto.

A versão 9 exige o mesmo balanceamento do machado em host e clientes, para que os rastros acompanhem o alcance usado pelo host.

A versão 10 envia posições dos jogadores a 30 Hz e mantém a arena a 20 Hz. A apresentação dos jogadores no cliente interpola no quadro de renderização. A aceleração, recuperação e esquiva seguem simuladas pelo host.

A versão 11 acrescenta as etapas do combo da lança à apresentação de combate. O host valida o clique, a janela e a stamina. Cada cliente recebe a variante animada e o aviso da próxima etapa.
