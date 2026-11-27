# Hub multiplayer

**Criar** mostra as opções necessárias para abrir uma sala. **Entrar por IP** acrescenta o endereço do host. O lobby separa os jogadores e o equipamento das configurações do host. A arena é a própria cena 3D do jogo, com um cartão que informa nome e característica do mapa. Os botões de ação continuam visíveis enquanto a lista ou as configurações rolam.

O quadro de jogadores identifica host, jogador local e prontidão em texto. O rodapé explica por que a sala aguarda. O botão principal marca ou cancela a prontidão. Quando todos estão prontos e há jogadores suficientes, o mesmo botão do host passa a iniciar a partida. O IP e a porta UDP aparecem para o host, que pode compartilhar o endereço com os demais. As telas de resultado reutilizam o quadro com os pontos.

A tipografia dos títulos usa Cinzel sob SIL Open Font License. A interface usa o tema do hub e as cenas e assets já presentes no projeto.

- Papéis e autoridade do host no lobby. [Steamworks](https://partner.steamgames.com/doc/features/multiplayer/matchmaking)
- Visibilidade de estado e feedback em ações. [Nielsen Norman Group](https://www.nngroup.com/articles/ten-usability-heuristics/)
- Prontidão e papéis legíveis sem depender de cor. [Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/ensure-no-essential-information-is-conveyed-by-a-colour-alone/)
- Organização de controles e rolagem. [Godot](https://docs.godotengine.org/en/stable/tutorials/ui/gui_containers.html)
- Origem da fonte. [Cinzel no Google Fonts](https://github.com/google/fonts/tree/main/ofl/cinzel)
