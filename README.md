# Guardião da Amazônia

![Logo do Guardião da Amazônia](assets/ui/logo_menu.png)

Jogo educativo 2D sobre alimentação saudável, ambientado em um mercado da Amazônia e desenvolvido em Godot. Você atende os pedidos dos moradores, aprende a combinar grupos de alimentos e identifica itens impróprios para consumo. O Sauim acompanha a partida e dá dicas ao longo da missão.

## Como jogar

1. Confira o pedido do cliente no HUD.
2. Interaja com uma barraca e arraste os alimentos para a cesta. Para devolver um item, clique ou toque nele na cesta da barraca correspondente.
3. Selecione na mochila os itens do pedido e interaja com o cliente para entregar.
4. Complete **26 pedidos** antes do fim do tempo. Conforme a missão avança, os pedidos passam a combinar mais grupos alimentares e as barracas passam a incluir alimentos impróprios para consumo.

O ícone de livro abre o glossário. Use a busca para encontrar um alimento e consultar informações sobre nutrição e conservação.

| Ação | Controle |
| --- | --- |
| Mover | **W**, **A**, **S**, **D** ou analógico virtual |
| Interagir | **E**, **Espaço** ou botão de interação na tela |
| Coletar e selecionar alimentos | Arraste para coletar na barraca e clique ou toque nos itens da mochila para selecionar |

## Rodar o projeto

1. Instale o [Godot 4.7.1](https://godotengine.org/download/archive/4.7.1-stable/), na edição padrão.
2. Clone ou baixe [este repositório](https://github.com/victorgmarinho/guardiao-da-amazonia).
3. No gerenciador de projetos do Godot, escolha **Importar** e selecione o arquivo [project.godot](project.godot) na raiz da pasta.
4. Abra o projeto e pressione **F5** para iniciar pelo menu principal.

O projeto inclui um [preset de exportação Android](export_presets.cfg). Para gerar um APK, instale os templates de exportação da mesma versão do Godot, configure o ambiente Android e escolha um caminho de saída na sua máquina. [Guia de exportação Android do Godot](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html)

## Estrutura do projeto

| Pasta | Conteúdo |
| --- | --- |
| [`scenes/market/`](scenes/market) | Cena da missão, geração de pedidos, clientes, barracas e itens |
| [`scenes/characters/`](scenes/characters) | Jogador, moradores e Sauim |
| [`scenes/environment/`](scenes/environment) | Elementos do cenário, como barcos, flores e árvores |
| [`scenes/ui/`](scenes/ui) | Menu, HUD, mochila da barraca, pausa, glossário e telas de história |
| [`data/foods/`](data/foods) | Recursos de alimentos e suas variantes próprias ou impróprias |
| [`assets/`](assets) | Arte, fontes, ícones e áudio |
| [`autoload/`](autoload) | Gerenciamento de áudio, diálogos ambientais e transições |
| [`tools/`](tools) e [`archive/`](archive) | Ferramentas de desenvolvimento e arquivos históricos |

A entrada do jogo é o [menu principal](scenes/ui/main_menu/main_menu.tscn). A [cena do mercado](scenes/market/main.tscn) reúne o cenário, o atendimento, as barracas e o HUD. O [gerador de pedidos](scenes/market/order_generator.gd) recebe o estágio e o catálogo de alimentos e escolhe os itens de um pedido candidato.
