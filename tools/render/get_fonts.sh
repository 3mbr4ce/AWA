#!/bin/sh
# Downloads the four free fonts (SIL Open Font License) that the slide scripts use, from github.com/google/fonts.
cd "$(dirname "$0")" && mkdir -p fonts && cd fonts || exit 1
b=https://raw.githubusercontent.com/google/fonts/main/ofl
for f in almendra/Almendra-Bold metamorphous/Metamorphous-Regular quattrocento/Quattrocento-Bold quattrocentosans/QuattrocentoSans-Bold; do
  curl -fsSLO "$b/$f.ttf" || echo "could not get $f"
done
