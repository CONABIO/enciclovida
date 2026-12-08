# Convierte duraciones de configuracion sin ejecutar codigo Ruby.
module DuracionCache
  UNIDADES = %w(second seconds minute minutes hour hours day days week weeks month months year years).freeze

  def self.parse(valor)
    return valor if valor.is_a?(ActiveSupport::Duration)
    return valor if valor.is_a?(Numeric) && valor.finite? && valor >= 0

    texto = valor.to_s.strip
    return Integer(texto, 10) if texto.match?(/\A[0-9]+\z/)
    coincidencia = /\A([0-9]+(?:\.[0-9]+)?)\.([a-z]+)\z/.match(texto)
    unless coincidencia && UNIDADES.include?(coincidencia[2])
      raise ArgumentError, 'Duracion de cache no permitida'
    end
    numero = coincidencia[1].include?('.') ? Float(coincidencia[1]) : Integer(coincidencia[1], 10)
    raise ArgumentError, 'Duracion de cache invalida' unless numero.finite?
    numero.public_send(coincidencia[2])
  end
end
