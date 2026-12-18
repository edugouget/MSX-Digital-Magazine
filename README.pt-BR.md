# Revista Digital para MSX2+ (MSX-DOS 2)

*English version: [README.md](README.md)*

Uma revista digital escrita em Assembly Z80. Ela roda como **MAGAZINE.COM** no **MSX-DOS 2**, num **MSX2+**, a partir de um **disquete de 720 KB**.

Há também uma **segunda montagem, para MSX2 com MSX-DOS 1, 64 KB de RAM e 128 KB de VRAM**. Ela sai do mesmo código-fonte. Veja [Versão MSX2 / MSX-DOS 1](#versão-msx2--msx-dos-1--64-kb).

| Capa (SCREEN 12) | Índice | Artigo em 2 colunas | Artigo em 1 coluna |
|---|---|---|---|
| ![capa](docs/1-capa.png) | ![menu](docs/2-menu.png) | ![2 colunas](docs/3-artigo-2colunas.png) | ![1 coluna](docs/4-artigo-1coluna.png) |

## Recursos

* **Capa em SCREEN 12**: 256×212 pontos em YJK, com 19.268 cores. É o modo com mais cores do MSX2+ (VDP V9958).
* **Índice e artigos em SCREEN 7**: 512×212 pontos, a maior resolução do VDP. Cabem 2 colunas de 40 letras ou 1 coluna de 82.
* **Índice navegável**: as setas ↑ ↓ escolhem o artigo e ENTER abre.
* **Interface em inglês, português ou espanhol**: o padrão é inglês; `@LANG PT`, `@LANG EN` ou `@LANG ES` no `MENU.TXT` escolhe o idioma dos rodapés, da palavra "Contents/Índice" e dos avisos.
* **Marcador de leitura**: com `@BOOKMARK` no `MENU.TXT`, a revista lembra o artigo e a página onde o leitor parou, num arquivo no próprio disquete, e volta para lá na próxima vez em que for aberta.
* **Joystick**: as setas e os botões A e B do joystick (porta 1 ou 2) fazem o mesmo que o teclado.
* **Artigos em TXT**: o texto é quebrado em linhas sozinho e paginado. Os comandos `@TITLE`, `@IMAGE`, `@COLUMN` e `@PAGE` dão títulos, imagens e quebras de coluna ou página.
* **Blocos de código** (`@CODE` … `@END`) para artigos técnicos: as linhas aparecem como estão, com espaços e TABs, numa faixa de cor própria.
* **Programas externos**: uma entrada do índice ou um **botão** dentro do artigo abre um `.COM`, `.BAT` ou `.BAS` do disquete. Quando o programa termina, a revista volta ao mesmo lugar.
* **Links entre artigos**: um botão `@LINK ARQUIVO.TXT texto` abre outro artigo; ESC volta para o artigo e a página de onde se veio. Os artigos ligados não precisam estar no índice.
* **Cabeçalho por artigo**: `@HEADER texto` num artigo troca o título do índice na faixa superior.
* **Extras opcionais no índice**: textos livres em qualquer lugar da tela (`@TEXT`), uma janela com o resumo do artigo selecionado (`@SUMMARY`, `@WINDOW`) e numeração que pode ser desligada (`@NUMBERS OFF`).
* **Pastas (subdiretórios)**: artigos, imagens e programas podem ficar em pastas do disquete, com `@FOLDER` no índice ou caminhos como `ARTIGOS/HISTORIA.TXT`.
* **Imagens no meio do texto**, centralizadas na coluna. Se uma imagem não couber no espaço que sobra, passa para a coluna ou página seguinte.
* **UTF-8**: os acentos do PC aparecem no MSX. O programa também aceita arquivos do Bloco de Notas antigo (Windows-1252/Latin-1), com detecção automática.
* **Cache em três níveis** (veja abaixo).

## Cache: por que as páginas ficam rápidas

1. **Cache de arquivos na memória mapeada.** No início, a revista pede ao MSX-DOS 2 até 192 KB da Memory Mapper (segmentos de 16 KB). Capa, índice, artigos e imagens são lidos do disquete **uma única vez** e passam a vir da RAM. O tamanho do cache aparece no rodapé do índice.
   - Quando um artigo novo não cabe, o cache é esvaziado e o artigo é carregado de novo.
   - Uma imagem que não cabe é lida direto do disquete.
   - Sem mapper livre, a revista funciona igual, só que lendo do disco.
2. **Cache de vídeo (pré-desenho).** A SCREEN 7 tem duas páginas de VRAM. Cada página da revista é desenhada na página de VRAM escondida e aparece de uma vez, sem efeito de "desenhando". Enquanto você lê, a **próxima** página já é desenhada escondida, e ao apertar → ela aparece instantaneamente. Se uma tecla for apertada no meio desse pré-desenho, ele é interrompido para responder na hora.
3. **Cache da fonte.** A fonte fica organizada em "planos" de linha, junto com uma máscara das linhas usadas e uma tabela que já converte cada linha de pontos nas cores atuais. Cada linha de texto é montada inteira e enviada ao VDP de uma vez, pulando as linhas vazias.

Medido no simulador (tempo de CPU do Z80 a 3,58 MHz; o tempo do disquete real fica por conta da coluna "lido do disco"):

| Ação | Versão anterior (BLOAD, sem cache) | Esta versão |
|---|---|---|
| Próxima página | 963 ms + 1,5 KB lido do disco | **0 ms**, nada lido do disco |
| Página anterior | 1.020 ms + 9,4 KB | 670 ms, nada lido do disco |
| Trocar 1/2 colunas | 712 ms + 9,4 KB | 476 ms, nada lido do disco |
| Voltar à capa | 763 ms + 55 KB | 730 ms, nada lido do disco |

## Como usar

| Onde | Tecla | Ação |
|---|---|---|
| Capa | qualquer tecla | abre o índice |
| Capa | ESC | volta ao MSX-DOS |
| Índice | ↑ ↓ | escolhe o artigo (a lista rola de página em página) |
| Índice | ENTER / ESPAÇO / → | abre o artigo (ou executa, se for um programa, marcado com »)|
| Índice | ESC | volta à capa |
| Artigo | → ↓ ESPAÇO ENTER | próxima página |
| Artigo | ← ↑ | página anterior |
| Artigo | C | alterna entre 1 e 2 colunas |
| Artigo | 1 a 4 | executa o botão (ou segue o link) com esse número |
| Artigo | TAB, depois ENTER | escolhe um botão e executa |
| Artigo | ESC | volta ao índice (ou ao artigo anterior, depois de um link) |

**Joystick** (porta 1 ou 2; o teclado continua valendo ao mesmo tempo):

| Onde | Joystick | Ação |
|---|---|---|
| Em todo lugar | botão A | o mesmo que ENTER |
| Em todo lugar | botão B | o mesmo que ESC (volta) |
| Índice | ↑ ↓ | escolhe o artigo |
| Índice | → | abre o artigo |
| Artigo | → ← | página seguinte / anterior |
| Artigo | ↑ ↓ | escolhem o botão da página (o A executa); numa página sem botões, mudam de página |

Segurando uma direção, ela se repete (depois de 0,4 s, cerca de 10 vezes por segundo). Os botões precisam ser soltos para valer de novo. As diagonais são ignoradas. O joystick também interrompe o pré-desenho de uma página, como uma tecla.

No prompt do MSX-DOS 2, digite `MAG`, que executa o `MAG.BAT`. O disquete gerado traz um `AUTOEXEC.BAT` que faz isso sozinho. Também dá para digitar `MAGAZINE`, mas assim os programas externos não abrem: a revista avisa e pede para usar o `MAG`. O programa também restaura a tela se for interrompido com CTRL+STOP. No MSX-DOS 1, ele só avisa que precisa do DOS 2 e sai.

## Idioma da interface

A interface da revista (rodapés de ajuda, a palavra sobre a lista, "Pág./Page", "(fim)", os avisos e o nome padrão da revista) vem em **inglês**. Uma linha no `MENU.TXT` escolhe outro idioma:

```
@LANG PT        ; português   (PT, PORTUGUESE)
@LANG EN        ; inglês      (o padrão, sem @LANG)
@LANG ES        ; espanhol    (ES, SPANISH)
```

| Texto | EN | PT | ES |
|---|---|---|---|
| sobre a lista | Contents | Índice | Índice |
| rodapé do índice | ↑ ↓ select · ENTER read · ESC cover | ↑ ↓ escolher · ENTER ler · ESC capa | ↑ ↓ elegir · ENTER leer · ESC portada |
| rodapé do artigo | Page 3 … (end) · ← → page · C 1/2 columns · ESC contents | Pág. 3 … (fim) · ← → página · C 1/2 colunas · ESC índice | Pág. 3 … (fin) · ← → página · C 1/2 columnas · ESC índice |

![interface em inglês, português e espanhol](docs/11-idiomas.png)

As mensagens que aparecem antes de o `MENU.TXT` ser lido (por exemplo "MAGAZINE requires an MSX2 or newer.", "MENU.TXT not found on the disk.") são sempre em inglês. Os comandos do `MENU.TXT` e dos artigos (`@TITLE`, `@FOLDER`, `@BUTTON`, `@CODE`...) continuam os mesmos.

Como funciona: os textos dos três idiomas ficam no fim do `MAGAZINE.COM`, depois da área de programa. Na partida, eles são copiados para uma área da VRAM fora da tela (página 1, 1F000h), porque a área de trabalho da revista ocupa esse lugar da RAM. Depois de ler o `MENU.TXT`, só o idioma escolhido volta para a RAM (cerca de 340 bytes: na página 1 na versão DOS 2, na página 3 na versão DOS 1).

## Marcador (posição de leitura)

Com a linha abaixo no `MENU.TXT`, a revista guarda o artigo e a página da última leitura e volta para eles na próxima vez em que for aberta. As duas versões (DOS 2 e DOS 1) fazem isso.

```
@BOOKMARK       ; também aceita @BOOKMARK
```

* **Onde:** no arquivo `BOOKMARK.DAT`, ao lado do `MENU.TXT`. Cada revista tem o seu marcador, porque cada uma está no seu disquete (ou pasta).
* **Quando grava:** quando o leitor sai de um artigo com ESC (ou o botão B), e só se a página mudou desde a última vez. A gravação custa um instante de disco, por isso não é feita a cada página. Se o micro for desligado no meio de um artigo, sem voltar ao índice, o marcador fica com a posição anterior.
* **Quando lê:** na partida da revista. A capa aparece como sempre; depois de uma tecla, a revista abre o artigo direto na página marcada, com o mesmo número de colunas. ESC vai para o índice, com esse artigo selecionado. ESC na capa sai, como sempre.
* **A volta de um programa** (`MAGPOS`) tem prioridade: a revista volta para onde o programa foi chamado, e o marcador não é usado.
* **Conteúdo:** uma linha de texto, como a do `MAGPOS`, mais o nome do artigo: `00001 00002 01931 00000 00002 HISTORIA.TXT` (artigo, página, posição da página no texto, bloco de código, colunas, arquivo). Se o `MENU.TXT` mudar e aquele item não for mais o mesmo arquivo, o marcador é ignorado e a revista começa pelo índice, como de costume. Para esquecer a posição, apague o `BOOKMARK.DAT`.
* **Disquete protegido contra gravação (ou outro erro de gravação):** a revista não mostra erro e continua funcionando; só deixa de tentar gravar o marcador até ser aberta de novo. No DOS 2, ela define uma rotina de erro de disco (`64h`) que responde "abortar" só enquanto o marcador é gravado, e a rotina de abortar volta para o índice. No DOS 1, o vetor de erro de disco (`DISKVE`) faz o mesmo.

Sem `@BOOKMARK`, a revista nunca grava no disquete, a não ser os arquivos usados para executar programas.

## O disquete

| Arquivo | O que é |
|---|---|
| `MSXDOS2.SYS`, `COMMAND2.COM` | o sistema, vindo do disquete modelo `system2/BASE.DSK` (MSX-DOS 2.44, da ASCII; não o redistribua), junto com `UTILS\`, `HELP\`, `REBOOT.BAT` etc. |
| `MAG.BAT` | abre a revista e os programas escolhidos nela (criado pelo `mkdisk.py`) |
| `AUTOEXEC.BAT` | o do disquete modelo com a linha `MAG` acrescentada (ou só `MAG`, criado pelo `mkdisk.py`) |
| `AUTOEXEC.BAS` | `CALL SYSTEM("MAG")`, para o caso de o micro iniciar no BASIC |
| `MAGAZINE.COM` | o programa (cerca de 10 KB) |
| `COVER.SCC` | a capa em SCREEN 12 (formato BSAVE ou bruto) |
| `COVER.SC8` | a mesma capa em SCREEN 8, usada num MSX2 (V9938) |
| `MENU.TXT` | o índice |
| `MENU.IMG` | a figura do índice |
| `ARTIGOS\`, `HISTORIA\` | pastas com os artigos (`*.TXT`) e as imagens deles (`*.IMG`) |
| `PROGS\` | programas abertos pelo índice ou por botões (no exemplo: `HELLO.COM` e `DEMO.BAS`) |

O `MAGAZINE.COM`, o `MENU.TXT`, a capa e o `MAG.BAT` ficam na pasta da revista (normalmente a raiz). O resto pode ficar onde você quiser, em pastas.

Para o disquete dar boot direto no MSX-DOS 2, há três caminhos:

* **Mais simples:** num MSX ou emulador com MSX-DOS 2, formate um disco de 720 KB (`FORMAT`), copie `MSXDOS2.SYS` e `COMMAND2.COM`, e depois os arquivos de `dist2/`.
* **Gerar a imagem a partir do disquete do sistema (recomendado):** `system2/BASE.DSK` é o disquete do MSX-DOS 2.44 e `system1/BASE.DSK` o do MSX-DOS 1.03. O `./build.sh` grava a revista sobre eles com `mkdisk.py --base`: o setor de boot, o sistema, o nome do volume, as pastas `UTILS` e `HELP` e os outros arquivos do disquete original continuam lá, com as datas originais. O sistema é gravado primeiro, nos mesmos clusters do original. O `AUTOEXEC.BAT` do MSX-DOS 2.44 é mantido e ganha a linha `MAG` antes do `reboot %1` final. O disco do DOS 1 não tem `AUTOEXEC.BAT`, então o `mkdisk.py` cria um. Use `--system-only` para levar só o sistema, o `AUTOEXEC.BAT` e o `REBOOT.BAT`, sem `UTILS` e `HELP`. Esses disquetes são da ASCII: use-os à vontade nas suas cópias, mas não os publique junto com a revista.
* **Gerar a imagem com os arquivos soltos:** coloque em `system2/` os arquivos `MSXDOS2.SYS` e `COMMAND2.COM`. Opcionalmente, coloque também `BOOT.DSK`, uma imagem de 720 KB formatada pelo próprio MSX-DOS 2, para copiar o setor de boot dela. Depois rode `./build.sh`.
* **No openMSX:** dá para usar uma pasta do PC como disco, com o MSX-DOS 2 na máquina.

## MENU.TXT e artigos

```
; linhas com ; são comentários
@TITLE MSX Revista Digital — Edição nº 1
@IMAGE MENU.IMG 288 44
@LIST 16 38 266
@COLOR SELECTION 1 6
BEMVINDO.TXT  Bem-vindo à revista digital
HISTORIA.TXT  A história do MSX
```

Comandos do `MENU.TXT`:

| Comando | Efeito |
|---|---|
| `@TITLE texto` | nome da revista no cabeçalho do índice |
| `@IMAGE FOTO.IMG x y` | figura no menu, com o canto em (x, y). x vai de 0 a 511 e y de 0 a 211. Sem x, a figura fica encostada à direita; sem y, fica na altura da lista. Até 4 figuras. |
| `@LIST x y largura` | posição e largura da lista de artigos. O padrão é `30 38 452`. Estreite a lista para ela não cobrir as figuras, porque ela é desenhada por cima. |
| `@COLOR ELEMENTO tinta fundo` | cores de uma parte da tela do **menu** (números da tabela abaixo; o fundo é opcional) |
| `@PALETTE cor R G B` | muda o tom de uma das 16 cores **no menu** (R, G e B de 0 a 7) |
| `@LANG PT` | idioma da interface: `EN` (padrão), `PT` ou `ES`. Veja [Idioma da interface](#idioma-da-interface). |
| `@BOOKMARK` | guarda a posição de leitura (`BOOKMARK.DAT`) e volta para ela na próxima vez. Veja [Marcador](#marcador-posição-de-leitura). |
| `@TEXT x y texto` | texto livre na tela do índice, sem link, em (x, y). Até 5 textos de 60 letras; cores do elemento `TEXT`. |
| `@SUMMARY texto` | na(s) linha(s) **depois** de um item: resumo daquele artigo, mostrado numa janela enquanto o item está selecionado. Várias linhas `@SUMMARY` se juntam. Itens sem `@SUMMARY` não mostram a janela. |
| `@WINDOW x y largura altura` | posição e tamanho da janela do resumo. O padrão é `288 156 212 40` (4 linhas de umas 34 letras). A janela sempre termina acima do rodapé: y vai até 182 e a altura é cortada para caber (no mínimo 16, uma linha). Cores do elemento `SUMMARY`. |
| `@NUMBERS OFF` | tira os números da frente dos itens (`@NUMBERS ON` volta; `NO` e `0` também desligam). As teclas numéricas continuam abrindo os programas. |
| `@FOLDER NOME` | pasta dos artigos e programas das linhas seguintes, até o próximo `@FOLDER`. `@FOLDER` sozinho volta para a pasta da revista. Veja [Pastas](#pastas-subdiretórios). |

### Cores por artigo e menu

Cada tela tem o seu próprio padrão de cores:

* **Menu:** usa os `@COLOR` e `@PALETTE` do `MENU.TXT`.
* **Artigo:** usa os `@COLOR` e `@PALETTE` escritos **no começo do próprio TXT**, antes do primeiro texto, `@TITLE`, `@IMAGE`, `@COLUMN` ou `@PAGE`. Linhas em branco e comentários (`@ texto`) podem vir antes.
* **O que não foi definido** fica com as cores padrão da tabela abaixo. Um artigo **não** herda as cores do menu nem de outro artigo.

A troca de paleta acontece no instante em que a página aparece. Ao voltar ao índice, a revista restaura as cores do menu.

```
@ Cores só deste artigo
@COLOR TEXT      1 9
@COLOR TITLE     9 12
@COLOR HEADER  9 12
@COLOR FOOTER    12 9
@COLOR BORDER      9
@PALETTE 9 0 0 2
@TITLE A história do MSX
Em 1983, ...
```

![artigo com cores próprias](docs/6-artigo-tema.png)

Elementos do `@COLOR` (pode escrever com ou sem acento):

| Elemento | O que pinta | Padrão (tinta fundo) |
|---|---|---|
| `TEXT` | texto dos artigos e fundo de todas as telas | 0 2 |
| `TITLE` | faixas `@TITLE` dentro dos artigos | 1 8 |
| `HEADER` | faixa de cima | 1 6 |
| `FOOTER` | faixa de baixo | 1 3 |
| `MENU` | itens da lista | 9, fundo do TEXT |
| `SELECTION` | item escolhido | 1 9 |
| `CONTENTS` | palavra "Índice" e o filete | 7, fundo do TEXT |
| `WARNING` | mensagens de arquivo não encontrado | 6, fundo do TEXT |
| `CODE` | blocos `@CODE` | 10 0 |
| `BUTTON` | botões `@BUTTON` e `@LINK` | 1 10 |
| `SUMMARY` | janela do resumo no índice (moldura na cor da tinta) | 9 1 |
| `BORDER` | borda da tela (só uma cor) | 0 |

A paleta padrão (16 cores). Toda tela começa com ela: o índice e cada artigo; ela só muda onde houver um `@PALETTE`. R, G e B vão de 0 a 7, na mesma forma do `@PALETTE`:

| nº | cor | R G B | nº | cor | R G B |
|---|---|---|---|---|---|
| 0 | preto | 0 0 0 | 8 | azul | 1 2 6 |
| 1 | branco | 7 7 7 | 9 | azul-marinho | 1 1 3 |
| 2 | creme (papel) | 7 7 6 | 10 | verde | 1 5 1 |
| 3 | cinza-escuro | 2 2 2 | 11 | verde-escuro | 0 2 0 |
| 4 | cinza | 4 4 4 | 12 | amarelo | 7 6 2 |
| 5 | cinza-claro | 6 6 6 | 13 | laranja | 7 4 1 |
| 6 | vermelho | 6 1 1 | 14 | marrom | 4 2 1 |
| 7 | vinho | 3 0 0 | 15 | azul-celeste | 3 5 7 |

Sem nenhum `@COLOR`, cada parte da tela usa a tinta e o fundo padrão da tabela de elementos acima. Um artigo não herda as cores do índice nem de outro artigo: ele começa sempre desta paleta e dessas cores, e muda só o que definir no começo do próprio TXT.

Exemplo de tema escuro para o menu (já está comentado no `MENU.TXT` de exemplo; no disquete de exemplo, o artigo "A história do MSX" tem um tema próprio):

```
@COLOR TEXT    1 9
@COLOR MENU    12
@COLOR SELECTION  9 12
@COLOR CONTENTS  15
@COLOR TITLE   9 15
@COLOR BORDER    9
@PALETTE 9 0 0 2
```

![menu com tema escuro](docs/5-menu-tema.png)

> As imagens `.IMG` usam a mesma paleta. Por isso, `@COLOR` não mexe nelas, mas `@PALETTE` muda também as cores das figuras que usam aquela cor. Escolha uma cor pouco usada nas fotos ou converta as fotos pensando nisso.

Nos artigos, escreva cada parágrafo numa linha só e deixe uma linha em branco entre os parágrafos. Os comandos vão no início da linha:

| Comando | Efeito |
|---|---|
| `@TITLE texto` | título em destaque |
| `@IMAGE FOTO.IMG` | insere a imagem |
| `@COLUMN` / `@PAGE` | pula para a próxima coluna / página |
| `@CODE` … `@END` | bloco de código |
| `@BUTTON PROG.COM texto` | botão que executa o programa |
| `@LINK OUTRO.TXT texto` | botão que abre outro artigo (veja [Links entre artigos](#links-entre-artigos)) |
| `@HEADER texto` | texto da faixa superior deste artigo, no lugar do título do índice |
| `@@texto` | mostra uma linha que começa com `@` |
| `@qualquer coisa` | comentário, não aparece |

Os comandos são escritos em inglês, em maiúsculas ou minúsculas (`@TITLE`, `@title`).

### Blocos de código

```
@CODE
; Imprime uma mensagem pelo MSX-DOS
	org	0100h
inicio:	ld	de,texto	; DE = mensagem
	ld	c,09h		; _STROUT
	call	0005h
	ret
@END
```

* **Linhas:** cada linha do arquivo é uma linha na tela, sem juntar palavras. Os espaços ficam como estão e o TAB avança até a próxima posição múltipla de 4 letras.
* **Linhas longas:** continuam na linha de baixo, cortadas na letra (40 letras em 2 colunas, 82 em 1 coluna).
* **Comandos dentro do bloco:** não valem. `@TITLE`, `@IMAGE` etc. aparecem como texto; só uma linha que começa com `@END` termina o bloco.
* **Páginas:** o bloco pode atravessar colunas e páginas.
* **Cores:** a faixa usa o elemento `CODE` do `@COLOR` (padrão: verde sobre preto).

### Programas externos

**No índice:** ponha um programa no lugar do artigo. Ele aparece com `»` e ENTER o executa:

```
HELLO.COM     Programa de exemplo (HELLO.COM)
DEMO.BAS      Demonstração em BASIC
```

**No artigo:** use um botão. Cada página aceita até 4 botões, numerados de 1 a 4 nessa página. Aperte o número, ou TAB para escolher e ENTER para executar. A cor do botão é o elemento `BUTTON` do `@COLOR`; o botão escolhido usa a cor de `SELECTION`. Sem texto, o botão mostra o nome do arquivo.

```
@BUTTON HELLO.COM Abrir o programa de exemplo
@BUTTON DEMO.BAS Demonstração em BASIC
```

![bloco de código e botão](docs/7-codigo-botao.png) ![botão escolhido com TAB](docs/8-botao-escolhido.png)

**Como funciona.** O MSX-DOS 2 não tem uma função para um programa carregar outro e depois voltar. Por isso a revista conversa com o `MAG.BAT` por **variáveis de ambiente**:

```
SET MAGBAT=1
SET MAGPROG=
SET MAGRET=
MAGAZINE
%MAGPROG%
%MAGRET%
```

1. Ao escolher um programa, a revista grava `MAGPROG` (o comando), `MAGRET=MAG` e `MAGPOS` (artigo, página, posição no texto e número de colunas). Depois restaura a tela e sai.
2. O lote executa `%MAGPROG%` e depois `%MAGRET%`, ou seja, `MAG`. Isso roda o `MAG.BAT` de novo, que reabre a revista.
3. Ao abrir, a revista lê e apaga `MAGPOS` e volta direto para a mesma página ou para o mesmo item do índice, sem passar pela capa.
4. Ao sair normalmente (ESC na capa), a revista apaga `MAGBAT` e o lote termina.

Tipos de programa:

* **`.COM` e `.BAT`:** são executados direto.
* **`.BAS`:** é executado com `BASIC PROG.BAS`. O BASIC não volta sozinho para o lote, então o programa deve terminar com `CALL SYSTEM("MAG")`, como no `DEMO.BAS` de exemplo.
* **Parâmetros:** o comando é só o nome do arquivo, sem parâmetros. Para passar parâmetros, crie um `.BAT` que chame o programa e aponte o botão para ele.

Voltar da página N para uma página anterior pode levar alguns décimos de segundo por página. Ao voltar de um programa, a revista só conhece a posição da página atual, e as anteriores são recalculadas na primeira vez.

### Links entre artigos

![botões de link e o artigo ligado com o seu cabeçalho](docs/13-link.png)

Todo botão cujo arquivo não é um programa (`.COM`, `.BAT`, `.BAS`) abre esse arquivo como artigo. `@LINK` é igual a `@BUTTON`, só deixa a intenção mais clara:

```
@LINK SIGLAS.TXT Glossário: as siglas do MSX
@LINK \HISTORIA\HISTORIA.TXT A história do MSX
```

* O link é escolhido como qualquer botão: pelo número, ou com TAB e ENTER (↑ ↓ e A no joystick).
* **ESC volta** para o artigo e a página onde estava o link. Dá para encadear até **4 níveis** de links; além disso, o link é ignorado.
* O cabeçalho do artigo ligado é o texto do botão, a não ser que o artigo tenha o seu próprio `@HEADER`.
* Os artigos ligados não precisam estar no `MENU.TXT`. No disquete de exemplo, o `SIGLAS.TXT` só é alcançado por link.
* Os caminhos seguem as regras dos botões: relativos à pasta do artigo atual, `\` a partir da pasta da revista, `..` para a pasta de cima. A versão DOS 1 usa só o nome do arquivo.
* O marcador (`@BOOKMARK`) e a volta dos programas guardam o artigo aberto **pelo índice** e a página onde estava o primeiro link.

![índice com textos livres, janela de resumo e numeração](docs/12-menu-resumo.png)

### Extras do índice: textos, resumo e numeração

Tudo opcional, no `MENU.TXT`:

```
@TEXT 26 150 Passe pelos artigos com as setas
@TEXT 26 162 para ver o resumo de cada um.
@WINDOW 288 158 216 40
;@NUMBERS OFF
BEMVINDO.TXT  Bem-vindo à revista digital
@SUMMARY Como navegar, imagens, programas e
@SUMMARY links que levam de um artigo a outro.
HISTORIA.TXT  A história do MSX
@SUMMARY Do padrão japonês de 1983 ao MSX2+.
```

* A janela do resumo só aparece nos itens que têm `@SUMMARY`; nos outros, a área dela é limpa. O texto é quebrado para caber na janela; o que não couber é cortado. Não ponha a janela sobre uma figura: a área limpa apagaria aquele pedaço dela.
* O resumo é lido do `MENU.TXT` (que está no cache) a cada troca de seleção: leva uns 0,08 s.
* O `@TEXT` é desenhado depois da lista, então pode ficar ao lado ou abaixo dela. Cuidado com as figuras (`@IMAGE`) e com a janela: tudo é desenhado por cima das figuras.

### Pastas (subdiretórios)

Os artigos, as imagens e os programas podem ficar em pastas. Os caminhos usam `/` ou `\` (tanto faz):

```
@FOLDER ARTIGOS
BEMVINDO.TXT  Bem-vindo à revista digital      → ARTIGOS\BEMVINDO.TXT
EDICAO.TXT    Como criar a sua própria edição  → ARTIGOS\EDICAO.TXT
@FOLDER
HISTORIA/HISTORIA.TXT  A história do MSX       → HISTORIA\HISTORIA.TXT
@FOLDER PROGS
HELLO.COM     Programa de exemplo              → PROGS\HELLO.COM
```

Regras:

* **No `MENU.TXT`**, os caminhos partem da pasta da revista ou da pasta do último `@FOLDER`. O `@IMAGE` do menu sempre parte da pasta da revista.
* **Dentro de um artigo**, `@IMAGE` e `@BUTTON` partem **da pasta do artigo**. Assim, um artigo e as suas imagens podem ir juntos para qualquer pasta, sem mudar nada no TXT.
* **`\` no começo** (`@IMAGE \LOGO.IMG`, `@BUTTON \PROGS\HELLO.COM`) parte da pasta da revista.
* **`..`** sobe uma pasta: no artigo `ARTIGOS\TECNICO.TXT`, `@BUTTON ..\PROGS\HELLO.COM` abre `PROGS\HELLO.COM`.
* Os programas são executados com o caminho (`PROGS\HELLO.COM`, `BASIC PROGS\DEMO.BAS`), mas a pasta atual continua a da revista. Um `.BAS` que volta com `CALL SYSTEM("MAG")` continua funcionando.
* Arquivos com o mesmo nome em pastas diferentes não se confundem, nem no cache.
* **Limites:** até 11 pastas diferentes por edição, somando as do índice e as dos artigos; o caminho de uma pasta tem até 23 letras e um caminho escrito no TXT tem até 32; nomes no padrão 8.3 (até 8 letras, ponto e 3 letras). Um caminho que passe desses limites aparece como "não encontrado".

Para gerar o disquete com pastas, passe ao `mkdisk.py` os caminhos relativos, a partir de onde os arquivos estão no PC. As pastas são criadas no disquete:

```sh
cd dist2
python3 ../tools/mkdisk.py magazine2.dsk MAGAZINE.COM COVER.SCC MENU.TXT MENU.IMG \
        ARTIGOS/BEMVINDO.TXT ARTIGOS/MICRO.IMG HISTORIA/HISTORIA.TXT PROGS/HELLO.COM
```

Um arquivo dado com caminho absoluto, ou com `..`, vai para a raiz do disquete.

## Versão MSX2 / MSX-DOS 1 / 64 KB

Para MSX2 com VDP V9938, MSX-DOS 1, 64 KB de RAM e 128 KB de VRAM (por exemplo, Panasonic FS-A1 ou Sony HB-F1). Ela é montada do mesmo `magazine.asm`:

```sh
pasmo --equ DOS1=1 src/magazine.asm MAGAZINE.COM
```

O `./build.sh` já gera as duas versões: `dist2/magazine2.dsk` (DOS 2) e `dist1/magazine1.dsk` (DOS 1). O texto, as colunas, as imagens, os blocos de código, os botões, as cores e o índice com rolagem funcionam igual. As diferenças:

| | Versão DOS 2 (MSX2+) | Versão DOS 1 (MSX2, 64 KB) |
|---|---|---|
| Capa | `COVER.SCC` em SCREEN 12 (19.268 cores) | `COVER.SC8` em SCREEN 8 (256 cores, com pontilhado). Num MSX2+, usa a `COVER.SCC` se ela estiver no disquete. |
| Arquivos | funções por *handle* do DOS 2 | FCB do DOS 1 (no máximo 3 abertos) |
| Pastas | sim | **não**: tudo fica na raiz, com no máximo 112 arquivos. Os caminhos escritos nos TXT (`ARTIGOS/X.TXT`, `..\PROGS\HELLO.COM`, `@FOLDER`) continuam aceitos: a versão DOS 1 usa só o nome do arquivo. Assim o mesmo `MENU.TXT` e os mesmos artigos servem para as duas versões. |
| Cache de arquivos | até 192 KB na Memory Mapper | **30 KB** nas páginas 1 e 2 da RAM (8000h–BFFFh e 4000h–78E1h), que ficam livres na TPA; a janela do índice, o histórico de links e os textos do menu ficam em 78E2h–7FFFh. Cabem o índice e o artigo aberto com as imagens dele; a capa é lida do disco. |
| Pré-desenho da página seguinte | igual (na VRAM) | igual |
| Volta dos programas | variáveis de ambiente | arquivos `RETURN.BAT` e `MAGPOS.DAT` |
| Sistema | `MSXDOS2.SYS`, `COMMAND2.COM` | `MSXDOS.SYS`, `COMMAND.COM` (também são da ASCII e não vêm no projeto; coloque-os em `system1/`) |
| Memória | TPA acima de C9A0h | TPA acima de CDD2h (um MSX de 64 KB com DOS 1 vai até cerca de D600h) |

**Programas no DOS 1.** O DOS 1 não tem variáveis de ambiente, então a revista conversa com o lote por arquivos. O `MAG.BAT` é:

```
MAGAZINE
RETURN
```

1. Ao escolher um programa, a revista grava o `RETURN.BAT` com duas linhas, `HELLO` e `MAG`, e o `MAGPOS.DAT` com a posição. Depois sai. O nome do programa vai sem a extensão, porque o `COMMAND.COM` do DOS 1 não aceita `HELLO.COM`; um `.BAS` vira `BASIC DEMO.BAS`.
2. O `MAG.BAT` chama o `RETURN.BAT`, que executa o programa e depois chama o `MAG` de novo.
3. A revista lê e apaga o `MAGPOS.DAT` e volta à mesma página.
4. Ao sair normalmente, a revista deixa o `RETURN.BAT` vazio e o lote termina. O `mkdisk.py --dos1` já cria o `MAG.BAT`, um `RETURN.BAT` vazio e o `AUTOEXEC.BAT`.

Cuidados:

* **O disquete não pode estar protegido contra gravação** para abrir programas: a revista grava dois arquivos pequenos. Num disquete protegido, a revista funciona, mas avisa no rodapé que não dá para abrir o programa.
* **Programas `.BAS`:** o Disk BASIC 1 só tem `CALL SYSTEM`, sem o comando entre parênteses, e não continua o lote. O programa deve terminar com `CALL SYSTEM`; de volta ao prompt, digite `MAG`. A revista reabre na mesma página, porque o `MAGPOS.DAT` ainda está lá. O `build.sh` gera o `DEMO.BAS` da versão DOS 1 com essa troca.
* **Erros de disco** (disquete retirado, setor ruim) são tratados pelas rotinas `DISKVE` e `BREAKV` do DOS 1. A revista restaura a tela de texto e volta ao prompt, em vez de mostrar a pergunta "Abort, Retry" escondida na tela gráfica.

**Verificação de hardware.** As duas versões conferem, na partida, a versão do MSX (byte 002Dh da ROM) e a VRAM (variável MODE). Num MSX1 ou com menos de 128 KB de VRAM, elas avisam e saem. A versão DOS 2 também usa a `COVER.SC8` quando roda num MSX2 com MSX-DOS 2; por isso o `build.sh` põe as duas capas no disquete.

![capa em SCREEN 8](docs/10-capa-screen8.png)

Conversão da capa para SCREEN 8:

```sh
python3 tools/png2sc8.py foto.jpg COVER.SC8 --preview previa.png   # --no-dither para desligar
```

Disquete da versão DOS 1 (tudo na raiz):

```sh
python3 tools/mkdisk.py --dos1 magazine1.dsk MSXDOS.SYS COMMAND.COM MAGAZINE.COM COVER.SC8 \
        MENU.TXT MENU.IMG *.TXT *.IMG HELLO.COM DEMO.BAS
```

## Gerar uma edição (no PC)

Requisitos: `pasmo` e Python 3 com `pillow` e `numpy`.

```sh
./build.sh      # monta MAGAZINE.COM, converte a arte e gera dist2/magazine2.dsk
```

```sh
pasmo src/magazine.asm MAGAZINE.COM
python3 tools/png2sc12.py foto.jpg COVER.SCC --preview previa.png      # capa SCREEN 12
python3 tools/png2img.py desenho.png DESENHO.IMG --width 240       # imagem (240 = 1 coluna)
python3 tools/png2img.py arte.png MENU.IMG --width 220            # figura do menu
python3 tools/mkdisk.py [--boot-from BOOT.DSK] magazine2.dsk MSXDOS2.SYS COMMAND2.COM \
        MAGAZINE.COM COVER.SCC MENU.TXT *.TXT *.IMG ARTIGOS/*.TXT PROGS/HELLO.COM   # cria MAG.BAT e AUTOEXEC
# ou sobre o disquete do sistema (boot, sistema, UTILS, HELP; AUTOEXEC.BAT ganha MAG):
python3 tools/mkdisk.py --base system2/BASE.DSK magazine2.dsk MAGAZINE.COM COVER.SCC MENU.TXT ...
python3 tools/mkdisk.py --dos1 --base system1/BASE.DSK magazine1.dsk MAGAZINE.COM COVER.SC8 ...
```

### Atualizar uma edição antiga

Edições escritas com os comandos antigos em português (`@TIT`, `@IMG`, `@COR TEXTO`, `@BOTÃO`, `@CÓDIGO` … `@FIM`, `@PASTA`, `@MARCADOR`...) são convertidas para os comandos em inglês com:

```
python3 tools/upgrade_commands.py MENU.TXT ARTIGOS/*.TXT
```

O arquivo mantém a codificação. `--check` só mostra quantas linhas mudariam. As linhas dentro de blocos de código não são mexidas.

### Converter uma página da web

`tools/site2rev.py` transforma uma página (URL ou arquivo `.html` salvo) num artigo da revista. Ele grava o TXT e as imagens já convertidas e gera a linha do índice:

```sh
python3 tools/site2rev.py https://exemplo.com/artigo.html -o dist2/ARTIGOS \
        --menu dist2/MENU.TXT --folder ARTIGOS
```

```
https://exemplo.com/artigo.html
  OMSXN001.IMG: 240x75  <- https://exemplo.com/img/micro.png
  OMSXNASC.TXT: 3 KB, 1 imagens

Linhas para o MENU.TXT:
  ARTIGOS/OMSXNASC.TXT  O MSX “nasceu” em 1983
```

| Na página | No artigo |
|---|---|
| `<h1>`–`<h6>` | `@TITLE` |
| parágrafos, `<div>`, `<br>` | parágrafos (linha em branco entre eles) |
| `<ul>`, `<ol>` | `• item` ou `1. item`; sublistas com `-` |
| `<pre>` | `@CODE` … `@END`, linha por linha, com as tabulações |
| `<img>`, `<picture>` | `@IMAGE NOMExxx.IMG`. Lê `src`, `srcset` e os atributos de carregamento tardio (`data-src`...). Pula ícones, imagens de 1 ponto e as que o Pillow não abre (como SVG). Põe as transparentes sobre fundo branco e não amplia as pequenas. |
| `<table>` | uma linha por fileira: `a \| b \| c` |
| `<blockquote>`, `<figcaption>` | parágrafo (a citação vai entre aspas) |

* **Conteúdo:** se a página tiver `<article>` ou `<main>`, só ele é usado. Menus, cabeçalhos, rodapés, barras laterais, botões de compartilhar, scripts, formulários e o que estiver escondido ficam de fora.
* **Caracteres:** os que a fonte da revista não tem são trocados por parecidos. Por exemplo, `‘’` vira `'`, `–` vira `-`, `½` vira `1/2`, `™` vira `(TM)`, e letras com acentos raros perdem o acento.
* **Limites:** linhas que começam com `@` são protegidas (`@@`) e palavras enormes, como URLs, são quebradas para caber na coluna. O artigo é cortado em 60 KB, e cada bloco de código, em 200 linhas.
* **Nomes:** os arquivos seguem o padrão 8.3. O nome vem do título (`--name` escolhe outro) e as imagens recebem um número: `OMSXN001.IMG`... Se já houver um TXT com o mesmo nome na pasta de saída, ele ganha um número.
* **Opções:**
  * `--max-images` (padrão 10): o espaço do disquete acaba rápido.
  * `--width 492`: imagens de página inteira.
  * `--no-images`, `--title`.
  * `--no-source`: tira a linha "Source: URL" do fim.
  * Na versão DOS 1, não use `--folder`: tudo vai para a raiz.
* **Requisitos:** só a biblioteca padrão do Python e o Pillow. Converta só páginas suas ou que você tem permissão para usar.

O formato `.IMG` é: largura (2 bytes) + altura (2 bytes) + linhas de `largura/2` bytes, com 2 pixels por byte. As cores vêm da paleta fixa de 16 cores (`tools/msxpal.py`, a mesma do `magazine.asm`).

## Detalhes técnicos

* **.COM carregado em 0100h.** Código e áreas de trabalho ficam abaixo de 4000h (0100h–33D6h na versão DOS 2, 0100h–3FD8h na versão DOS 1). Algumas tabelas ficam na página 3, entre C000h e C7A0h: posições das páginas, botões, variáveis de ambiente, diretório do cache, temas, nome da revista, figuras do menu, tabela de pastas e o último marcador. O montador recusa o programa se a área baixa passar de 4000h. Na partida, se a TPA (a pilha) não passar de C9A0h, a revista avisa "Not enough memory" e sai. Na versão DOS 2, os textos do idioma escolhido ficam em 4000h–4153h a janela do índice (13 itens) em 4154h–4563h, seguida do histórico de links (4 níveis), do cabeçalho do artigo e dos textos do menu até 4871h, e a fonte em 4900h: só a própria revista os lê, nunca durante uma chamada ao DOS (os caminhos vão para o DOS por um buffer na página 3), então a página 1 serve.
* **Mapa de memória:** a página 1 (4000h–7FFFh) é ocupada pela ROM do disco e pelo kernel do DOS 2 durante interrupções (H.TIMI), BDOS e EXTBIO. A página 2 (8000h–BFFFh) é a janela do cache. Por isso a **pilha fica onde o MSX-DOS a coloca, no topo da TPA (página 3)**. Se a TPA terminar abaixo de C000h, o cache é desligado.
* **BIOS:** chamado via `CALSLT` (EXPTBL e EXBRSA para a SUB-ROM). A fonte da ROM é lida com `RDSLT`.
* **Arquivos:** usam as funções por *handle* do MSX-DOS 2 (`43h` abrir, `48h` ler, `4Ah` posicionar, `45h` fechar). Os programas externos usam as variáveis de ambiente (`6Bh` ler, `6Ch` gravar). O marcador é gravado com `44h` criar e `49h` escrever. O programa define uma rotina de abortar (`63h`) para restaurar a tela e uma rotina de erro de disco (`64h`) para o marcador.
* **Memory Mapper:** usa as rotinas de suporte obtidas por `EXTBIO` (D=4, E=2): `ALL_SEG`, `PUT_P2` e `GET_P2`. Os segmentos alocados são liberados pelo DOS ao sair.
* **Páginas de VRAM:** são escolhidas por R#2 e o desenho vai para a página escondida (bit A16 em R#14; DY+256 no HMMV). O pré-desenho checa a fila do teclado (PUTPNT/GETPNT) a cada palavra.
* **Índice sem limite prático:** aceita até 255 artigos ou programas, bem mais do que um disquete de 720 KB costuma guardar. A memória guarda só os itens visíveis (até 13). Ao passar da borda com ↑ ↓, a lista salta uma página inteira e relê os títulos do `MENU.TXT`, que fica no cache. Isso leva cerca de 0,6 s; mover dentro da página é imediato. Quando a lista não cabe, o índice mostra "14-26 de 41" ao lado da palavra Índice.

  ![índice com 41 itens](docs/9-indice-longo.png)
* **Pastas:** cada arquivo guarda um número de pasta (0 = pasta da revista). A tabela de pastas tem 12 posições de 24 bytes na página 3. O caminho completo, como `HISTORIA\CORES.IMG`, é montado na hora de abrir. O cache compara o nome e o número da pasta.
* **Limites:** artigos de no máximo 64 KB; 24 arquivos no cache; 11 pastas; imagens de até 184 linhas por coluna; 4 botões por página; 4 níveis de links; 5 textos no índice.

## Testes

`tools/simulator.py` enche a RAM com lixo aleatório, como numa máquina real, e interrompe com erro se a pilha estiver fora da página 3 em qualquer chamada ao DOS/BIOS ou com interrupções ligadas. Ele emula o Z80 e o essencial do VDP (2 páginas da SCREEN 7, YJK, HMMV, paleta), do BIOS (CALSLT/RDSLT), do MSX-DOS 2 e da Memory Mapper. Ele lê os arquivos de dentro do `.DSK`, salva um PNG a cada tecla e mostra o tempo de CPU e os bytes lidos do disco. Use `--mapper 0` para testar sem cache. Uma tecla terminada em `!` é apertada durante o pré-desenho, para testar a interrupção. O simulador também faz o papel do `MAG.BAT`: mostra o programa que seria executado e reabre a revista com as mesmas variáveis de ambiente. Com `--no-bat`, roda a revista sozinha. O joystick é simulado com `JUP`, `JDOWN`, `JLEFT`, `JRIGHT` (direções) e `JA`, `JB` (botões) na lista de teclas.

```sh
python3 tools/simulator.py dist2/magazine2.dsk cbios_main_msx2_br.rom screens/ "ENTER,DOWN,ENTER,RIGHT,c,ESC"
```

Cenários testados: mapper de 256 KB, de 128 KB (cache de 32 KB, capa lida do disco) e sem mapper; links entre artigos (3 níveis, ESC voltando para a página certa em cada nível, cabeçalho vindo do botão e do `@HEADER`); a janela do resumo mudando com ↑ ↓; `@TEXT`; `@NUMBERS OFF`; a janela escondida nos itens sem `@SUMMARY` e mantida acima do rodapé; interrupção do pré-desenho; 1 e 2 colunas; arquivos UTF-8 e Windows-1252; blocos de código atravessando páginas; programas pelo índice, por número e por TAB+ENTER; volta numa página que começa dentro de um bloco de código; revista aberta sem o `MAG.BAT`; artigos, imagens e programas em pastas (com `@FOLDER`, caminho direto, `\` e `..`), o mesmo nome em pastas diferentes e uma pasta que não existe; a navegação só com o joystick (índice, artigos, botões A e B, escolha de botão com ↑ ↓); disquetes gravados sobre o do MSX-DOS 2.44 e o do 1.03; a interface em inglês, português e espanhol (`@LANG`), nas duas versões; o marcador (`@BOOKMARK`) nas duas versões: gravado ao sair do artigo, não regravado quando a página não mudou, a sessão seguinte voltando à mesma página (também a página 7 de um artigo de 61 KB lido do disco, com ← recalculando as páginas anteriores), um marcador de um arquivo que não está mais no `MENU.TXT` (ignorado) e um disquete protegido contra gravação (a revista continua e para de tentar). O simulador avisa cada arquivo pedido que não está no disco.

Para a versão DOS 1, use `--dos1`. O simulador passa a oferecer só as funções do MSX-DOS 1 (FCB) e interrompe com erro se o programa chamar uma função do DOS 2. Ele também faz o papel do `MAG.BAT` do DOS 1, com o `RETURN.BAT` e o `MAGPOS.DAT` gravados no disquete simulado. O VDP segue a ROM: com a ROM de MSX2 do C-BIOS ele é um V9938, sem YJK; com a de MSX2+, um V9958. `--vram 64` simula um micro com 64 KB de VRAM.

O disquete simulado guarda o que a revista grava de uma execução do `MAG.BAT` para a outra (o arquivo `.DSK` nunca é alterado). `--save-to PASTA` salva os arquivos gravados (por exemplo o `BOOKMARK.DAT`) numa pasta do PC no fim, e `--add ARQUIVO` põe um arquivo do PC no disquete antes de começar; juntos, testam o marcador em duas sessões. `--write-protect` simula um disquete protegido contra gravação: no DOS 2, o simulador chama a rotina de erro de disco da revista e depois a de abortar, como o MSX-DOS 2 faz.

```sh
python3 tools/simulator.py dist1/magazine1.dsk cbios_main_msx2_br.rom screens/ "ENTER,DOWN,ENTER,ESC" --dos1
```

Cenários testados na versão DOS 1: MSX2 (V9938) com capa em SCREEN 8; MSX2+ com capa em SCREEN 12; a mesma sequência de teclas da versão DOS 2, com os programas pelo índice e por botões (inclusive `..\PROGS\HELLO.COM`, que vira `HELLO.COM`); páginas lidas do cache de 30 KB idênticas às lidas do disco; a volta pelo `RETURN.BAT` e pelo `MAGPOS.DAT`; os avisos de MSX1 e de 64 KB de VRAM. A versão DOS 2 foi testada num DOS 1 (avisa que precisa do MSX-DOS 2) e num MSX2 com DOS 2 (capa em SCREEN 8).

> O simulador não reproduz o tempo real do VDP nem o MSX-DOS de verdade. Em particular, os erros de disco são simulados só de forma simplificada (`--write-protect`), e no DOS 1 não confirma se o `COMMAND.COM` aceita `BASIC PROGRAMA.BAS`. O `COMMAND.COM`, o lote e o BASIC são simulados de forma simplificada. Antes de distribuir, teste no openMSX (por exemplo, Panasonic FS-A1WSX com MSX-DOS 2, ou Panasonic FS-A1 ou Sony HB-F1 com MSX-DOS 1) ou numa máquina real.

## Licença

O código-fonte, as ferramentas e a edição de exemplo estão sob a [Licença MIT](LICENSE). Os arquivos de sistema do MSX-DOS (`MSXDOS2.SYS`, `COMMAND2.COM`, `MSXDOS.SYS`, `COMMAND.COM`) e os disquetes-modelo de `system2/` e `system1/` pertencem à ASCII e **não** fazem parte deste repositório nem desta licença.
