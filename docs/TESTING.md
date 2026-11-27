# Testes

Importe o projeto com `godot --headless --editor --import --path .`. Execute `bash tests/network.sh` na raiz para validar duas instâncias via UDP loopback. Em desktop, abra duas janelas para conferir cursor, enquadramento, os controles de cada jogador e o retorno ao menu na desconexão.

O teste automatizado cobre entrada com IP inválido, spawn inicial, câmera local, projeção da mira, movimento de ambos os peers, snapshots, despawn, reconexão e retorno ao menu após saída do host. A renderização e o uso de mouse e teclado em janelas reais precisam de validação em uma sessão gráfica. LAN e Hamachi ficam para a fase de distribuição.
