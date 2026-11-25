class ActualizarEstadisticasJob < ApplicationJob
  queue_as :estadisticas

  OPERACIONES = {
    "general" => :guarda_estadisticas,
    "naturalista" => :estadisticas_naturalista,
    "conabio" => :estadisticas_conabio,
    "wikipedia" => :estadisticas_wikipedia,
    "eol" => :estadisticas_eol,
    "tropicos" => :estadisticas_tropicos_service,
    "maccaulay" => :estadisticas_maccaulay,
    "snib" => :estadisticas_SNIB,
    "mapas" => :estadisticas_mapas_distribucion
  }.freeze

  def perform(especie_id, operacion)
    metodo = OPERACIONES.fetch(operacion.to_s)
    especie = Especie.find(especie_id)
    especie.public_send(metodo)
  end
end
