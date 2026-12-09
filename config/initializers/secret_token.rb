# La clave de seguridad se proporciona mediante el entorno.
# En desarrollo Rails puede utilizar su mecanismo local.

if Rails.env.production? || ENV["SECRET_KEY_BASE"].present?
  Rails.application.config.secret_key_base =
    ENV.fetch("SECRET_KEY_BASE")
end
