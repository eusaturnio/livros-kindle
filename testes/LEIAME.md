# Testes

Rodam no Linux, com o KOReader de computador em `/home/claude/ko/VERSAO/lib/koreader`, o Livros servido em `localhost:8123` e o Drive de mentira (`drive_falso.py`). Os caminhos estão nos arquivos.

- `casos.py` e `junta.lua`: 9.000 situações ao acaso, comparadas com o código do aplicativo.
- `prepara.py` e `t_mapa.lua`: posições e trechos de texto, comparados com o aplicativo.
- `t_letra.lua` e `t_avisos.lua`: janela Aa, painel e notificações.
- `t_ler.lua` e `t_app.py`: leitura, marcação e volta ao aplicativo.
- `zera.sh`: recomeça o Drive de mentira com os livros de exemplo; rode antes de `tudo.sh`.
- `t_barra.lua`: barra de baixo, Ajustes, lidos do ano, recentes e marcação única.
- `t_ano.lua`: páginas do livro impresso, rodapé, tela de descanso e as três telas do Meu ano.
- `t_livro.lua`: a aba do livro, as estatísticas da leitura, a lista e os cards do Início e a estante de quatro.
- `t_painel.lua`: painel de cima em PDF e quadrinho, e a limpeza da tela entre as telas.
- `t_melhora.lua`: os botões de Melhorias da janela Aa.
- `t_descanso.lua`: tela de descanso, contas da leitura e lidos no ano.
- `t_unidos.lua`: livros iguais que o aplicativo une.
- `t_pdf.lua`, `t_dois.lua`: PDF, quadrinhos, conflitos, quedas e acesso vencido.
- `atualiza.sh`: atualização normal, corrompida, que não abre e que trava.
- `tudo.sh`: todos de uma vez, nas duas versões do KOReader.
