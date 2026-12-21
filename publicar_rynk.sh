#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

MENSAJE="${1:-Actualización de Rynk}"

echo "==> 1/5 Instalando dependencias de Flutter..."
flutter pub get

echo "==> 2/5 Analizando código y ejecutando pruebas..."
flutter analyze
flutter test

echo "==> 3/5 Compilando APK release..."
flutter build apk --release

echo "==> 4/5 Copiando APK a docs/rynk.apk..."
cp build/app/outputs/flutter-apk/app-release.apk docs/rynk.apk

echo "==> 5/5 Subiendo cambios a origin/main..."
git add -A
if git diff --cached --quiet; then
  echo "No hay cambios nuevos para confirmar."
else
  git commit -m "$MENSAJE"
fi
git push origin main

echo "==> ¡Listo! Rynk publicado en https://rynk.shaminket.com"
