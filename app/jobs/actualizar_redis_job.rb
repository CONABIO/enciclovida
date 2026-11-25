class ActualizarRedisJob < ApplicationJob
  queue_as :redis

  def perform(especie_id, opciones = {})
    especie = Especie.find(especie_id)
    especie.guarda_redis(opciones.deep_symbolize_keys)
  end
end
