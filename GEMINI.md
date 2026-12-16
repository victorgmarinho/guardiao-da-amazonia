# Contexto do Projeto Godot
- Engine: Godot 4.7.1
- Assets importantes: O projeto utiliza imagens (`.png`) e áudios (`.ogg`) essenciais para a experiência.
- Como lidar com mídia: Não tente ler o conteúdo binário de `.png`, `.ogg` ou da pasta `.godot/`. Em vez disso, verifique as referências a esses arquivos nos scripts (`.gd`), cenas (`.tscn`), recursos (`.tres`) e arquivos `.import` para checar organização, caminhos válidos e carregamento.

