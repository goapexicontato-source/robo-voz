# robo-voz (GoApexi)

Grava a narração dos vídeos da GoApexi com a voz do Ed, de graça. É uma cópia do robô do Canal Tião Poupador
(30/11/2026). A voz de referência e os textos vão cifrados; as gravações voltam cifradas.

- `gerar.py`: grava uma fala, frase a frase, escuta cada frase e regrava as que saírem mal.
- `tom.py`: mede se a pergunta sobe no fim e se o espanto varia.
- `fala.json`: as pronúncias escolhidas de ouvido (cada linha: expressão, como a voz lê).
- `narrar.sh`: pede a gravação e traz o resultado, já com a voz acelerada 1,15 vezes (só a voz, o tom não muda).

Uso: escrever `textos/<nome>.txt` (uma fala por linha), `bash narrar.sh <nome>`, esperar a rodada acabar e
`bash narrar.sh <nome> trazer <rodada>`.
