#!/bin/bash
set -e
cd "$(dirname "$0")"

echo "Majesty v0.3 setup"
echo "=================="

if ! command -v ollama >/dev/null 2>&1; then
  echo "Ollama is not installed yet. Opening the official download page..."
  open "https://ollama.com/download"
  echo "Install Ollama, launch it, then double-click setup.command again."
  read -r -p "Press Return to close..." _
  exit 0
fi

echo "Ollama found."

if ! ollama list 2>/dev/null | awk 'NR>1 {print $1}' | grep -Eq '^qwen3:8b($|-)'; then
  echo "Qwen3 8B is not installed. Downloading it now..."
  ollama pull qwen3:8b
else
  echo "Qwen3 8B is already installed."
fi

echo "Opening Majesty in Xcode..."
open Majesty.xcodeproj

echo "Done. In Xcode select My Mac and press Run."
echo "After first launch, allow Microphone + Speech and enable Majesty in Privacy & Security > Accessibility."
read -r -p "Press Return to close..." _
