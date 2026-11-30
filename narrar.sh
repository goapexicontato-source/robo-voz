#!/usr/bin/env bash
# Grava um texto com a voz do Ed, de graca, no GitHub da GoApexi, e traz o resultado para saida/.
# Uso: bash narrar.sh <nome>        (le textos/<nome>.txt: UMA fala por linha, sem linhas vazias)
#      bash narrar.sh <nome> trazer <numero-da-rodada>   (so traz e monta uma rodada que ja acabou)
# Sai: saida/<nome>.mp3 (a voz acelerada VOZ_RITMO vezes, como no Tiao: so a voz, o tom nao muda)
#      saida/<nome>-normal.mp3 (sem acelerar, para comparar) e saida/<nome>-relatorio.json
set -u
cd "$(dirname "$0")"
NOME="$1"; MODO="${2:-pedir}"; RODADA="${3:-}"
CONTA=goapexicontato-source; REPO=$CONTA/robo-voz
VOZ_RITMO="${VOZ_RITMO:-1.15}"
export VOZ_SENHA="$(grep '^VOZ_SENHA=' .env | cut -d= -f2-)"
[ -n "$VOZ_SENHA" ] || { echo "ERRO: falta a VOZ_SENHA no .env"; exit 1; }
export GH_TOKEN="$(gh auth token -u $CONTA)"

if [ "$MODO" = "pedir" ]; then
  [ -f "textos/$NOME.txt" ] || { echo "ERRO: nao existe textos/$NOME.txt"; exit 1; }
  N=$(grep -c "" "textos/$NOME.txt")
  openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -in "textos/$NOME.txt" -out "textos/$NOME.enc" -pass env:VOZ_SENHA || exit 1
  git add "textos/$NOME.enc" && git commit -q -m "texto $NOME (cifrado)" -- "textos/$NOME.enc"
  git push -q origin main || { echo "ERRO: o envio falhou"; exit 1; }
  PARTES="[$(seq -s, 0 $((N - 1)))]"
  # EXAG=1.0 bash narrar.sh <nome>  muda a expressao (0.8 e a aprovada no Tiao a 18/11)
  gh workflow run voz.yml -R $REPO -f texto="$NOME" -f partes="$PARTES" -f exag="${EXAG:-0.8}" || exit 1
  sleep 8
  RODADA=$(gh run list -R $REPO --workflow voz.yml --limit 1 --json databaseId --jq '.[0].databaseId')
  echo "RODADA $RODADA ($N falas). Quando acabar: bash narrar.sh $NOME trazer $RODADA"
  exit 0
fi

[ -n "$RODADA" ] || { echo "ERRO: falta o numero da rodada"; exit 1; }
TMP="saida/.tmp-$NOME"; rm -rf "$TMP"; mkdir -p "$TMP"
gh run download "$RODADA" -R $REPO -D "$TMP" || { echo "ERRO: nao consegui trazer a rodada"; exit 1; }
: > "$TMP/lista.txt"; echo "[" > "saida/$NOME-relatorio.json"; I=0
while [ -f "$TMP/parte-$I/parte-$I.enc" ]; do
  openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -in "$TMP/parte-$I/parte-$I.enc" -out "$TMP/p$I.wav" -pass env:VOZ_SENHA || exit 1
  openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -in "$TMP/parte-$I/parte-$I.json.enc" -out "$TMP/p$I.json" -pass env:VOZ_SENHA || exit 1
  [ $I -gt 0 ] && { echo "file 'pausa.wav'" >> "$TMP/lista.txt"; echo "," >> "saida/$NOME-relatorio.json"; }
  echo "file 'p$I.wav'" >> "$TMP/lista.txt"; cat "$TMP/p$I.json" >> "saida/$NOME-relatorio.json"
  I=$((I + 1))
done
echo "]" >> "saida/$NOME-relatorio.json"
[ $I -gt 0 ] || { echo "ERRO: a rodada nao trouxe nenhuma fala"; exit 1; }
SR=$(ffprobe -v error -show_entries stream=sample_rate -of csv=p=0 "$TMP/p0.wav")
ffmpeg -v error -y -f lavfi -i "anullsrc=r=$SR:cl=mono" -t 0.6 "$TMP/pausa.wav"
# em DUAS etapas, como no Tiao: juntar e normalizar numa so cortava o fim
ffmpeg -v error -y -f concat -safe 0 -i "$TMP/lista.txt" -c copy "$TMP/tudo.wav" || exit 1
ffmpeg -v error -y -i "$TMP/tudo.wav" -af "loudnorm=I=-16:TP=-1.5" -c:a libmp3lame -q:a 2 "saida/$NOME-normal.mp3" || exit 1
ffmpeg -v error -y -i "$TMP/tudo.wav" -af "atempo=$VOZ_RITMO,loudnorm=I=-16:TP=-1.5" -c:a libmp3lame -q:a 2 "saida/$NOME.mp3" || exit 1
rm -rf "$TMP"
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "saida/$NOME.mp3")
echo "PRONTO: $I falas, ${D}s a ${VOZ_RITMO}x -> saida/$NOME.mp3"
