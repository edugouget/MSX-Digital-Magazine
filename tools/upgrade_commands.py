#!/usr/bin/env python3
"""
upgrade_commands.py - rewrites MENU.TXT and article files written with the
old Portuguese commands (@TIT, @IMG, @COR, @BOTÃO, @CÓDIGO ... @FIM, @PASTA,
@MARCADOR...) with the English commands the magazine now accepts.

Usage:
    python3 upgrade_commands.py FILE.TXT [FILE.TXT ...]       (rewrites them)
    python3 upgrade_commands.py --check FILE.TXT ...           (only lists)

The file keeps its encoding (UTF-8 or Windows-1252). Lines inside a code
block are not touched, except the @FIM that closes it. Lines that start
with @@ (text that starts with @) are also converted when they show an old
command, so articles that explain the commands stay right.
"""
import sys
import unicodedata

COMMANDS = {
    "TIT": "TITLE", "TITULO": "TITLE",
    "IMG": "IMAGE", "IMAGEM": "IMAGE",
    "COL": "COLUMN", "COLUNA": "COLUMN",
    "PAG": "PAGE", "PAGINA": "PAGE",
    "CODIGO": "CODE", "FIM": "END",
    "BOTAO": "BUTTON", "PROGRAMA": "BUTTON",
    "COR": "COLOR", "CORES": "COLOR",
    "PALETA": "PALETTE",
    "PASTA": "FOLDER", "DIR": "FOLDER",
    "LISTA": "LIST",
    "MARCADOR": "BOOKMARK",
    "IDIOMA": "LANG",
    "CABECALHO": "HEADER",
    "TEXTO": "TEXT",
    "RESUMO": "SUMMARY",
    "JANELA": "WINDOW",
    "NUMERAR": "NUMBERS",
}
ELEMENTS = {
    "TEXTO": "TEXT", "TITULO": "TITLE", "CABECALHO": "HEADER",
    "RODAPE": "FOOTER", "SELECAO": "SELECTION", "INDICE": "CONTENTS",
    "AVISO": "WARNING", "CODIGO": "CODE", "BOTAO": "BUTTON",
    "RESUMO": "SUMMARY", "BORDA": "BORDER",
}
ONOFF = {"NAO": "OFF", "SIM": "ON"}


def plain(word):
    """upper case without accents"""
    w = unicodedata.normalize("NFD", word.upper())
    return "".join(c for c in w if unicodedata.category(c) != "Mn")


def split_word(s):
    """first word (letters only, with accents) and the rest"""
    i = 0
    while i < len(s) and (s[i].isalpha()):
        i += 1
    return s[:i], s[i:]


def convert_line(line, in_code):
    """returns (new line, in_code after it)"""
    prefix = "@@" if line.startswith("@@") else "@"
    if not line.startswith("@"):
        return line, in_code
    word, rest = split_word(line[len(prefix):])
    key = plain(word)
    if in_code:
        if prefix == "@" and key == "FIM":
            return "@END" + rest, False
        return line, True
    if key not in COMMANDS:
        return line, in_code
    new = COMMANDS[key]
    if new in ("COLOR",):                   # @COR ELEMENT ink background
        sp = rest[:len(rest) - len(rest.lstrip())]
        el, tail = split_word(rest.lstrip())
        rest = sp + ELEMENTS.get(plain(el), el) + tail
    elif new == "NUMBERS":
        sp = rest[:len(rest) - len(rest.lstrip())]
        val, tail = split_word(rest.lstrip())
        rest = sp + ONOFF.get(plain(val), val) + tail
    if prefix == "@" and new == "CODE":
        in_code = True
    return prefix + new + rest, in_code


def convert_text(text):
    out, in_code, changes = [], False, 0
    for line in text.split("\n"):
        cr = line.endswith("\r")
        body = line[:-1] if cr else line
        new, in_code = convert_line(body, in_code)
        if new != body:
            changes += 1
        out.append(new + ("\r" if cr else ""))
    return "\n".join(out), changes


def main():
    args = sys.argv[1:]
    check = "--check" in args
    files = [a for a in args if a != "--check"]
    if not files:
        print(__doc__)
        return 1
    for f in files:
        raw = open(f, "rb").read()
        try:
            text, enc = raw.decode("utf-8"), "utf-8"
        except UnicodeDecodeError:
            text, enc = raw.decode("cp1252"), "cp1252"
        new, n = convert_text(text)
        print(f"{f}: {n} line(s) {'to change' if check else 'changed'}")
        if n and not check:
            open(f, "wb").write(new.encode(enc))
    return 0


if __name__ == "__main__":
    sys.exit(main())
