# Evita registrar direcciones de correo en parametros HTTP.
Rails.application.config.filter_parameters += [
  :correo,
  :email
]
