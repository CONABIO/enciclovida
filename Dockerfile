FROM ruby:3.4.13-bookworm

ENV BUNDLER_VERSION=2.5.23
ENV XDG_RUNTIME_DIR=/tmp/runtime-root

ARG WKHTMLTOX_VERSION=0.12.6.1-3

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      ca-certificates \
      curl \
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
    apt-get install -y --no-install-recommends /tmp/wkhtmltox.deb && \
    rm -f /tmp/wkhtmltox.deb && \
    mkdir -p "${XDG_RUNTIME_DIR}" && \
    chmod 700 "${XDG_RUNTIME_DIR}" && \
    /usr/local/bin/wkhtmltopdf --version && \
    rm -rf /var/lib/apt/lists/*

RUN gem install bundler -v "${BUNDLER_VERSION}"

WORKDIR /workspace/enciclovida

COPY docker/docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

RUN chmod +x /usr/local/bin/docker-entrypoint.sh

ENTRYPOINT ["docker-entrypoint.sh"]

CMD ["bundle", "exec", "rails", "server", "-b", "0.0.0.0"]
