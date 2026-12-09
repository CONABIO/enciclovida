
require_relative 'boot'
require 'rails/all'
require 'uri'
require 'open-uri'
require 'csv'
require File.expand_path('../config', __FILE__)

CONFIG = BuscadorConfig.new(
  ENV.fetch(
    'ENCICLOVIDA_CONFIG',
    File.expand_path('../config.yml', __FILE__)
  )
)

# Prioridades heredadas.
# Se conservan temporalmente para compatibilidad.
USER_PRIORITY = 0
NOTIFICATION_PRIORITY = 1
USER_INTEGRITY_PRIORITY = 2
INTEGRITY_PRIORITY = 3
OPTIONAL_PRIORITY = 4

Bundler.require(*Rails.groups)

# General settings
SITE_URI = URI.parse(CONFIG.site_url.to_s)

unless SITE_URI.is_a?(URI::HTTP) && SITE_URI.host.present?
  raise ArgumentError, 'CONFIG.site_url debe ser una URL HTTP o HTTPS valida'
end

IP = SITE_URI.host
PORT = SITE_URI.port.to_s
SITE_NAME = CONFIG.site_name
SITE_NAME_SHORT = CONFIG.site_name_short || SITE_NAME

require_relative '../lib/blurrily_resilient_client'

BLURRILY_HOST = ENV.fetch('BLURRILY_HOST', '127.0.0.1')

FUZZY_NOM_COM = BlurrilyResilientClient.new(
  host: BLURRILY_HOST,
  db_name: 'nombres_comunes'
)

FUZZY_NOM_CIEN = BlurrilyResilientClient.new(
  host: BLURRILY_HOST,
  db_name: 'nombres_cientificos'
)

module Buscador
  class Application < Rails::Application

    config.load_defaults 8.0

    # Compatibilidad durante la transicion de cookies y sesiones.
    config.action_dispatch.cookies_serializer = :hybrid
    config.active_support.key_generator_hash_digest_class = OpenSSL::Digest::SHA1

    # Mantener el procesador de imagenes disponible en Docker.
    config.active_storage.variant_processor = :mini_magick

    Encoding.default_external = Encoding::UTF_8
    Encoding.default_internal = Encoding::UTF_8

    config.time_zone = 'Mexico City'
    config.active_support.to_time_preserves_timezone = :zone

    config.middleware.use I18n::JS::Middleware

    # =====================================================
    # SOLID QUEUE
    # =====================================================

    config.active_job.queue_adapter = :solid_queue

    config.solid_queue.connects_to = {
      database: { writing: :queue }
    }

    # =====================================================
    # LIBRERIAS HEREDADAS
    # =====================================================

    config.autoload_paths << "#{config.root}/lib"
    config.eager_load_paths += Dir[Rails.root.join('lib')]

    # Modelos heredados que utilizan constantes
    # de nivel superior.
    rutas_modelos_legacy = Dir[
      Rails.root.join('app', 'models', '*/')
    ].reject do |ruta|
      %w[admin api fichas geoportal pmc metamares].include?(File.basename(ruta))
    end

    config.autoload_paths.concat(rutas_modelos_legacy)
    config.eager_load_paths.concat(rutas_modelos_legacy)

    # Compatibilidad de modelos administrativos
    # con Zeitwerk.
    initializer 'buscador.zeitwerk_admin_catalogos',
                before: :setup_main_autoloader do

      Rails.autoloaders.main.collapse(
        Rails.root.join('app/models/admin/catalogos').to_s
      )
    end

    # =====================================================
    # SESIONES
    # =====================================================

    ActiveRecord::SessionStore::Session.table_name = 'sessions'

    # =====================================================
    # DEVISE Y ACTION MAILER
    # =====================================================

    config.action_mailer.default_url_options = {
      host: CONFIG.site_url
    }

    config.active_support.escape_html_entities_in_json = false

    # =====================================================
    # CORREO ELECTRONICO
    # =====================================================

    Mail.defaults do
      retriever_method(
        :imap,
        {
          address: CONFIG.smtp.address,
          user_name: CONFIG.smtp.user_name,
          password: CONFIG.smtp.password
        }
      )

      delivery_method(
        :smtp,
        address: CONFIG.smtp.address,
        user_name: CONFIG.smtp.user_name,
        password: CONFIG.smtp.password
      )
    end

  end
end
