#!/bin/sh
# Хиймэл ачаалал (Лаб 13): оршин суугчаар нэвтэрч, хэдэн хуудсыг давтан нээнэ.
#   sh monitoring/load.sh 600      → 600 удаагийн давталт (≈ хэдэн минут)
N=${1:-300}
URL=${URL:-http://localhost:8080}
JAR=$(mktemp)
curl -s -o /dev/null -c "$JAR" -X POST -d "email=saraa@example.com" "$URL/auth/dev"
i=0
while [ "$i" -lt "$N" ]; do
  for p in /app /app/parking /app/invoices /app/cars /login /nope; do
    curl -s -o /dev/null -b "$JAR" "$URL$p" &
  done
  wait
  i=$((i + 1))
done
rm -f "$JAR"
echo "дууслаа: $N давталт"
