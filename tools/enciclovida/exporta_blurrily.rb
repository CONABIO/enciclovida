require 'rubygems'

def exporta_a_blurrilly
  host = ENV.fetch('BLURRILY_HOST', '127.0.0.1')

  client_cientifico = Blurrily::Client.new(
    host: host,
    db_name: 'nombres_cientificos'
  )

  client_comun = Blurrily::Client.new(
    host: host,
    db_name: 'nombres_comunes'
  )

  contador_especies = 0
  contador_nombres = 0
  contador_taxones = 0

  Especie
    .where(EstadoRegistro: 1)
    .includes(:nombres_comunes)
    .find_each(batch_size: 1000) do |taxon|

    nombres = taxon.nombres_comunes_para_indexacion

    if nombres.size > 100
      raise "Taxon #{taxon.id} supera el limite de 100 nombres"
    end

    nombre_cientifico = taxon.nombre_cientifico.to_s.strip

    if nombre_cientifico.present?
      client_cientifico.put(nombre_cientifico, taxon.id)
      contador_especies += 1
    end

    nombres.each_with_index do |datos, index|
      referencia = taxon.send(
        :nombre_comun_a_id_referencia,
        index + 1
      )

      client_comun.put(datos[:nombre], referencia)
      contador_nombres += 1
    end

    contador_taxones += 1

    if (contador_taxones % 1000).zero?
      puts "#{contador_taxones} taxones | #{contador_nombres} nombres comunes"
    end
  end

  puts "\n=== RESULTADOS ==="
  puts "Taxones procesados: #{contador_taxones}"
  puts "Nombres cientificos: #{contador_especies}"
  puts "Nombres comunes: #{contador_nombres}"
end

start_time = Time.now

exporta_a_blurrilly

puts "Terminado en #{(Time.now - start_time).round(2)} segundos."
