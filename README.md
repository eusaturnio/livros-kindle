# Livros no Kindle

O [Livros](https://github.com/eusaturnio/livros) dentro do Kindle, como plugin do [KOReader](https://github.com/koreader/koreader). A estante, o ponto da leitura, as marcações, as notas e as metas são os mesmos do aplicativo, pelo Google Drive.

![Início, aba do livro, Tela de descanso e Meu ano](imagens/telas.png)

## Instalar

Precisa de um Kindle com jailbreak e KOReader de abril de 2025 ou mais novo (testado nas versões 2025.04 e 2026.07.1).

1. Baixe este repositório em **Code › Download ZIP** e abra o arquivo no computador.
2. Ligue o Kindle pelo cabo e copie a pasta `livros.koplugin` inteira para `koreader/plugins`.
3. Desligue o cabo e abra o KOReader. O Livros aparece sozinho.

As próximas versões chegam pelo próprio Kindle.

## Credencial

Para entrar com o Google, o Kindle usa um código que você confirma no celular. O Google só permite isso com uma credencial própria para esse tipo de aparelho, criada uma vez.

1. No computador, abra [console.cloud.google.com/auth/clients](https://console.cloud.google.com/auth/clients) e escolha, no alto, **o mesmo projeto do Folha e do Livros** (o número dele é 21817430219). Em outro projeto o Kindle não enxerga os seus livros.
2. Toque em **Criar cliente**. Em tipo de aplicativo, escolha **TVs e dispositivos de entrada limitada**. O nome pode ser `Livros Kindle`.
3. Baixe o arquivo JSON da credencial. O nome começa com `client_secret`.
4. Em **Público-alvo**, confira o status de publicação. Em **Teste**, o login vence a cada 7 dias; em **Em produção**, ele dura.
5. Ligue o Kindle pelo cabo e copie o arquivo para `koreader/livros`. Essa pasta aparece depois que o Livros abre pela primeira vez.
6. No Livros, toque em **Entrar com Google** e siga a tela.

**Não envie esse arquivo para o GitHub.** Ele fica só no Kindle.

## Letra e layout

Com um livro aberto, toque no meio da página e depois em **Aa**. A página muda atrás da janela enquanto você escolhe, e as escolhas valem para todos os livros de texto.

- **Temas:** quatro prontos e um seu.
- **Fonte:** as do aplicativo e, se existirem no aparelho, as do próprio Kindle, como a Bookerly e a Amazon Ember. Elas são lidas do Kindle; não fazem parte deste repositório.
- **Layout:** alinhamento, margens e espaço entre linhas, parágrafos, palavras e letras.
- **Melhorias:** contraste, negrito, traço mais nítido e divisão de palavras.

A letra dos menus muda em **Ajustes › Tela › Letra dos menus**.

## Início

- **Lista de capas:** toque no título, na seta, para trocar entre os adicionados recentemente, os Favoritos e o Quero ler.
- **Cards:** em **Ajustes › Tela › Cards do Início**, escolha a meta de hoje, os lidos do ano ou os dois. Os dois ficam lado a lado (1×1) ou um por vez na linha inteira (1×2); nesse caso, toque na bolinha ou deslize para ver o outro.

## Aba do livro

Toque no livro para virar e ler a sinopse na contracapa; outro toque desvira. Se o movimento ficar lento no seu Kindle, desligue em **Ajustes › Tela › Livro em movimento**. A leitura abre pelo botão.

## Meu ano

No Início, ao lado da meta, ficam os livros terminados no ano e as suas três melhores notas. Tocar em uma capa abre a aba do livro; tocar no resto do quadro abre a página do ano.

Deslize entre as três telas:

- **Como foi o ano:** livros, páginas, metas alcançadas, o pódio dos três melhores e o calendário dos seus dias.
- **O seu gosto:** gêneros, autor mais lido, livro mais longo, livros parecidos e escritores a conhecer, sempre da sua estante.
- **Todos os lidos:** a lista por nota, com a data, as páginas e a sua marcação mais recente.

Toque no ano, no alto, para ver outro. Aparecem os anos com algum livro terminado ou dia de leitura.

## Páginas

Nos livros de texto, o total vem da edição impressa informada pelo Google Livros, e a página atual é calculada pela proporção do texto. Em **Mais informações › Páginas** você digita o total da sua edição, que fica só neste Kindle. Em **Ajustes › Livros e leitura › Contagem de páginas** dá para voltar à contagem do aplicativo. A meta diária sempre conta como no aplicativo.

Na leitura, o rodapé mostra o nome do livro e a porcentagem. Toque na porcentagem para ver as páginas.

## Barra de baixo

Em **Ajustes › Tela › Barra de baixo** você muda a ordem dos itens e o tamanho da barra.

## Marcações

No Kindle há um tipo só de marcação, em cinza. Ao selecionar um trecho, toque em **Marcar** ou em **Observação** para escrever a sua; as curtas que você já usou aparecem para tocar. No aplicativo, as marcações feitas aqui ficam em amarelo, com a observação como nota, e as antigas mantêm a cor delas.

## Tela de descanso

Em **Ajustes › Tela › Tela de descanso** você escolhe o que aparece quando o Kindle dorme com o KOReader aberto: a capa do livro atual, as estatísticas da leitura (a semana, a previsão de término, o ritmo e as duas últimas marcações), ou a tela do próprio KOReader. O tempo, os dias e o ritmo de cada livro são contados a partir da versão 1.2.0 e ficam só neste Kindle. Em aparelhos com os anúncios da Amazon, o KOReader não controla essa tela.

## Painel e notificações

Deslize do alto da tela para baixo, nas telas ou na leitura. Ali ficam Wi‑Fi, sincronizar, modo escuro, limpar a tela, dormir, ajustes, brilho e os avisos: livros novos, leitura em outro aparelho, meta batida, atualização disponível e problemas com o Drive. Na leitura, o menu do KOReader continua no toque no alto da página e nos três pontos.

## Atualizar

O Livros procura mudanças na pasta `livros.koplugin` da branch `main`, no máximo a cada 6 horas e quando há Wi‑Fi. Em **Ajustes › Sistema › Atualizações pelo GitHub** dá para escolher entre avisar antes, atualizar sozinho e desligar.

Cada envio à `main` que mexe nessa pasta vira uma atualização, e a primeira linha da mensagem do commit aparece no Kindle como novidade. Ao publicar, mude também o número em `livros.koplugin/versao.lua`.

A troca só acontece depois que todos os arquivos chegaram e foram conferidos. Se a versão nova não abrir, ou derrubar o KOReader logo na primeira vez, a anterior volta sozinha e a defeituosa não é oferecida de novo. Livros, marcações e acesso ficam em `koreader/livros`, fora do plugin.

## Como a sincronização funciona

- O Kindle lê os mesmos arquivos da pasta `Livros` do Drive e só grava em dois tipos que já existem: `Dados/Título.json` e `Dados/biblioteca.json`. Ele nunca cria, renomeia ou apaga nada no Drive.
- Adicionar e excluir livros é no aplicativo, no celular ou no computador. **Tirar do Kindle** apaga só o arquivo daqui.
- As regras para juntar mudanças de dois aparelhos são as de `js/nuvem.js` do Livros.
- Quando o aplicativo une dois livros iguais, o que você leu e marcou aqui na cópia que saiu passa para a que ficou.
- As fichas e as capas vêm primeiro. O livro inteiro só é baixado quando você abre.
- Fitas adesivas e desenhos à mão não aparecem no Kindle, mas continuam guardados.

Se mudar o formato dos arquivos no aplicativo, mude aqui também.

## Arquivos

| Arquivo | Função |
|---|---|
| `main.lua` | Entrada; devolve a versão anterior se a nova falhar |
| `livros_app.lua` | Liga o Livros ao KOReader |
| `livros_casa.lua` | Telas |
| `livros_tela.lua`, `livros_capa.lua` | Desenho, capas e estante em 3D |
| `livros_leitura.lua` | Abrir o livro, controles e janela de marcar |
| `livros_letra.lua` | Letra da leitura e janela Aa |
| `livros_descanso.lua` | Tela de descanso |
| `livros_avisos.lua` | Painel do alto e notificações |
| `livros_livro.lua` | Texto do aplicativo → EPUB, e posição ↔ página |
| `livros_sinc.lua`, `livros_junta.lua` | Sincronização e junção |
| `livros_google.lua`, `livros_rede.lua` | Entrada com o Google, Drive e rede |
| `livros_atualiza.lua` | Atualização pelo GitHub |
| `livros_dados.lua`, `livros_zip.lua`, `livros_base.lua` | Dados deste aparelho |

`ferramentas_recursos.py` refaz as fontes e os ícones a partir do repositório do Livros. `testes/` roda o plugin num KOReader de computador, ligado a um Drive de mentira e ao aplicativo de verdade.
