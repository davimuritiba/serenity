# Firebase Emulator Suite (Auth + Firestore) para desenvolver o Serenity sem conta no Google.
FROM node:22-trixie-slim

RUN apt-get update \
 && apt-get install -y --no-install-recommends openjdk-21-jre-headless \
 && rm -rf /var/lib/apt/lists/*

RUN npm install -g firebase-tools@14.11.0 \
 && firebase setup:emulators:firestore \
 && firebase setup:emulators:ui

WORKDIR /app
EXPOSE 4000 4400 4500 8080 9099 9150

# Importa os dados salvos (se existirem) e exporta ao parar o container.
# `exec` para o firebase receber o sinal de parada e exportar antes de sair.
CMD ["sh", "-c", "if [ -f /dados/firebase-export-metadata.json ]; then IMPORT='--import /dados'; fi; exec firebase emulators:start --project demo-serenity $IMPORT --export-on-exit /dados"]
