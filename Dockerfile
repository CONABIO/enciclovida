# syntax=docker/dockerfile:1

# ==========================================================
# BASE COMUN
# ==========================================================

FROM ruby:3.4.13-bookworm AS base

ENV BUNDLER_VERSION=2.5.23
ENV XDG_RUNTIME_DIR=/tmp/runtime-root

ARG WKHTMLTOX_VERSION=0.12.6.1-3

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      imagemagick \
      ca-certificates \
      curl \
      git \
      build-essential \
      libpq-dev \
      default-libmysqlclient-dev \
      pkg-config \
      fontconfig \
      util-linux \
      fonts-dejavu-core \
      fonts-noto-core \
      fonts-noto-cjk && \
    update-ca-certificates && \
    curl -fL \
      "https://github.com/wkhtmltopdf/packaging/releases/download/${WKHTMLTOX_VERSION}/wkhtmltox_${WKHTMLTOX_VERSION}.bookworm_amd64.deb" \
      -o /tmp/wkhtmltox.deb && \
    apt-get install -y --no-install-recommends \
      /tmp/wkhtmltox.deb && \
    rm -f /tmp/wkhtmltox.deb && \
    mkdir -p "${XDG_RUNTIME_DIR}" && \
    chmod 700 "${XDG_RUNTIME_DIR}" && \
    /usr/local/bin/wkhtmltopdf --version && \
    rm -rf /var/lib/apt/lists/*

RUN gem install bundler -v "${BUNDLER_VERSION}"

WORKDIR /workspace/enciclovida

COPY docker/docker-entrypoint.sh \
     /usr/local/bin/docker-entrypoint.sh

RUN chmod +x /usr/local/bin/docker-entrypoint.sh

ENTRYPOINT ["docker-entrypoint.sh"]

CMD ["bundle", "exec", "rails", "server", "-b", "0.0.0.0"]

# ==========================================================
# DESARROLLO
# ==========================================================

FROM base AS development

ENV RAILS_ENV=development
ENV RACK_ENV=development

# ==========================================================
# COMPILACION DE PRODUCCION
# ==========================================================

FROM base AS build

ENV RAILS_ENV=production
ENV RACK_ENV=production
ENV BUNDLE_WITHOUT=development:test:doc
ENV BUNDLE_DEPLOYMENT=true
ENV BUNDLE_PATH=/usr/local/bundle

COPY Gemfile Gemfile.lock ./
COPY vendor/gems/soulmate/ vendor/gems/soulmate/

RUN bundle install --jobs 2 --retry 3

# Compatibilidad de levenshtein-ffi
RUN set -e; \
    GEM_DIR="$(bundle show levenshtein-ffi)"; \
    if [ -s "$GEM_DIR/lib/levenshtein.so" ] && \
       [ ! -e "$GEM_DIR/ext/levenshtein/levenshtein.so" ]; then \
      ln -sfn ../../lib/levenshtein.so \
        "$GEM_DIR/ext/levenshtein/levenshtein.so"; \
    fi

COPY . .

RUN mkdir -p tmp/pids tmp/cache log public/assets

# Compilar sin acceso a servicios externos.
# Las configuraciones utilizadas son ficticias.

RUN --network=none \
    cp docker/build/database.yml config/database.yml && \
    export ENCICLOVIDA_CONFIG=/workspace/enciclovida/docker/build/config.yml && \
    export SECRET_KEY_BASE="$(ruby -rsecurerandom -e 'print SecureRandom.hex(64)')" && \
    export REDIS_URL=redis://127.0.0.1:6379/0 && \
    export BLURRILY_HOST=127.0.0.1 && \
    export ASSETS_PRECOMPILE=true && \
    bundle exec rake assets:precompile && \
    bundle exec rake pdf:assets && \
    rm -f config/database.yml && \
    rm -rf tmp/cache && \
    find log -type f -delete

# ==========================================================
# PRODUCCION
# ==========================================================

FROM base AS production

ENV RAILS_ENV=production
ENV RACK_ENV=production
ENV RAILS_LOG_TO_STDOUT=true
ENV RAILS_SERVE_STATIC_FILES=true
ENV BUNDLE_WITHOUT=development:test:doc
ENV BUNDLE_DEPLOYMENT=true
ENV BUNDLE_PATH=/usr/local/bundle
ENV XDG_RUNTIME_DIR=/tmp/runtime-enciclovida

RUN groupadd --gid 1000 enciclovida && \
    useradd --uid 1000 \
      --gid 1000 \
      --create-home \
      --shell /bin/bash enciclovida

COPY --from=build /usr/local/bundle /usr/local/bundle

COPY --from=build --chown=root:enciclovida /workspace/enciclovida /workspace/enciclovida

# Permitir lectura del codigo al usuario de produccion
RUN chmod -R g+rX,g-w /workspace/enciclovida

RUN rm -rf docker/build && \
    mkdir -p \
      tmp/pids \
      tmp/cache \
      log \
      storage \
      db/blurrily \
      public/validaciones \
      public/descargas_resultados \
      public/uploads \
      public/system \
      public/pdfs \
      public/javascripts \
      app/assets/javascripts/i18n \
      "${XDG_RUNTIME_DIR}" && \
    chown -R enciclovida:enciclovida \
      tmp log storage db/blurrily \
      public/validaciones \
      public/descargas_resultados \
      public/uploads \
      public/system \
      public/pdfs \
      public/javascripts \
      app/assets/javascripts/i18n \
      "${XDG_RUNTIME_DIR}" && \
    chmod 700 "${XDG_RUNTIME_DIR}"

USER enciclovida

EXPOSE 3000

CMD ["bundle", "exec", "rails", "server", "-b", "0.0.0.0", "-p", "3000"]
