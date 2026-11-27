#!/usr/bin/env bash
set -e
cd /workspace/enciclovida
if [ "${1:-}" = "bundle" ]; then
  if ! bundle check; then
    echo 'Faltan gemas. Instalando dependencias del Gemfile.lock...'
    bundle install --jobs 2 --retry 3
  fi
fi
if [ "${1:-}" = "bundle" ] && [ "${2:-}" = "exec" ] && [ "${3:-}" = "rails" ] && [ "${4:-}" = "server" ]; then
  rm -f tmp/pids/server.pid
fi
# Compatibilidad de levenshtein-ffi con Ruby 3.4
if [ "${1:-}" = "bundle" ]; then
  GEM_DIR=$(bundle show levenshtein-ffi 2>/dev/null || true)

  if [ -n "$GEM_DIR" ] && \
     [ -s "$GEM_DIR/lib/levenshtein.so" ] && \
     [ ! -e "$GEM_DIR/ext/levenshtein/levenshtein.so" ]; then
    echo "Corrigiendo biblioteca nativa de levenshtein-ffi..."
    ln -sfn ../../lib/levenshtein.so \
      "$GEM_DIR/ext/levenshtein/levenshtein.so"
  fi
fi

exec "$@"
