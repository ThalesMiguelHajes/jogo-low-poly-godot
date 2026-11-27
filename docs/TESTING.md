# Testes

Importe o projeto com `godot --headless --editor --import --path .`. Execute `bash tests/network.sh` na raiz para validar duas instâncias via UDP loopback. Em desktop, abra duas janelas para conferir cursor, enquadramento, os controles de cada jogador e o retorno ao menu na desconexão.

O teste automatizado cobre entrada com IP inválido, spawn inicial, câmera local, projeção da mira, movimento de ambos os peers, snapshots, despawn, reconexão e retorno ao menu após saída do host. A renderização e o uso de mouse e teclado em janelas reais precisam de validação em uma sessão gráfica. LAN e Hamachi ficam para a fase de distribuição.

Execute `bash tests/network.sh tests/combat.gd` para o teste de combate. Ele verifica bloqueio frontal e traseiro, quebra de guarda, custo e cooldown da esquiva, ataque enviado pelo cliente, dano único por golpe, knockback, stamina replicada, morte e respawn com vida restaurada.

A suíte de rede também verifica a seleção replicada de armas diferentes, o cooldown e o avanço da lança. A suíte de combate diferencia clique curto de golpe carregado e verifica parry, alcance do machado, custo e acerto radial do giro, e cooldown. Alcance percebido e feedback visual requerem teste em duas janelas.

Execute `bash tests/network.sh tests/match.gd` para validar prontidão, seleção de arma e cor no lobby, placar de FFA, rodadas de LMS e replicação das telas de resultado. O teste usa uma eliminação controlada para verificar o fluxo de partida. A suíte de combate continua exercitando golpes enviados pelo cliente.

A aparência dos modelos e o encaixe das armas na câmera top-down precisam de conferência em duas janelas.

Execute `bash tests/network.sh tests/chaos.gd` para validar configuração de caos, posse exclusiva, soltura, novo pickup, impacto de corpo rígido, dano, knockback e barril quebrado. O teste também verifica aviso de armadilha, dano único durante a ativação e replicação no cliente. A conferência visual de arremessos e indicativos de perigo permanece manual.

Execute `bash tests/network.sh tests/arenas.gd` para validar piso e espaço livre nos spawns, piso nas posições de objetos e eventos, chamas em cadeia, alavanca, troca de arena entre os peers, eliminação por queda e respawn na arena correta. A amostra headless mede o trecho de script que atualiza oito personagens e oito objetos por arena. FPS, GPU e legibilidade visual exigem uma sessão gráfica.

A conferência gráfica do hub usou duas janelas a 1152 × 720. O fluxo passou por criação, aba de configuração, entrada por IP, prontidão dos dois jogadores e início da partida pelo host.

Execute `bash tests/network.sh tests/modes.gd` para validar os cinco modos novos. A suíte verifica balanceamento com preferências em conflito, fogo amigo, colina contestada e rotativa, roubo e devolução de bandeira, melhor de três encerrada na segunda vitória e substituição das armas por punhos na Taverna. O cliente confirma os resultados replicados. Cenas com mais de dois jogadores e a leitura visual dos objetivos ainda precisam de teste em partidas reais.

As suítes de combate e caos verificam rastro e impacto no cliente, o roteamento dos cliques com item na mão e o bloqueio após uma nova pressão com as mãos livres. Uma cena temporária em modo gráfico permitiu conferir o encaixe no rig e os rastros de espada, machado e lança.

A suíte de rede verifica que a esquiva do host produz um rastro visível no cliente e que o efeito desaparece sozinho.

A suíte de combate compara a aceleração e velocidade em diagonal e em linha reta, verifica a aceleração de reversão e testa pedidos de esquiva perto do fim da recuperação. A comparação da sensação dos controles entre host e cliente em partida continua manual.

A suíte de rede aciona os cliques da lança no cliente e verifica as janelas e animações replicadas. A suíte de combate testa a varrida lateral, o giro nas costas, dano único por golpe, a expiração da janela e a transição para um ataque carregado.
