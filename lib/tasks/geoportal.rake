require Rails.root.join('lib', 'geo_atopo').to_s
namespace :geoportal do

  # Todos los rakes del redis en el groportal
  namespace :redis do
    def indexar_regiones_geoportal(modelo)
      tipo = modelo.name.demodulize.downcase
      batch_size = Integer(ENV.fetch("BATCH_SIZE", "100"))

      abort "BATCH_SIZE invalido" unless batch_size.between?(1, 1000)

      ruta = Rails.root.join(
        "public", "topojson", "#{tipo}.geojson"
      )

      geometrias = JSON.parse(File.read(ruta))

      abort "GeoJSON invalido: #{ruta}" unless geometrias.is_a?(Hash)

      total = modelo.count
      correctos = 0
      errores = 0

      inicio = Process.clock_gettime(
        Process::CLOCK_MONOTONIC
      )

      puts "\n=== INDEXANDO #{tipo.upcase} ==="
      puts "Registros: #{total}"
      puts "Geometrias: #{geometrias.size}"
      puts "Lote: #{batch_size}"

      scope = modelo.campos_min.campos_geom.reorder(nil)

      ActiveRecord::Base.while_preventing_writes do
        scope.find_each(batch_size: batch_size) do |region|
          begin
            region.guarda_redis(geometrias: geometrias)
            correctos += 1
          rescue StandardError => error
            errores += 1

            puts "[ERROR] #{tipo} ID=#{region.region_id}: " \
                 "#{error.class}: #{error.message}"
          end

          procesados = correctos + errores

          if (procesados % 100).zero? || procesados == total
            porcentaje = procesados * 100.0 / [total, 1].max

            puts format(
              "%d/%d (%.2f%%) | Correctos: %d | Errores: %d",
              procesados,
              total,
              porcentaje,
              correctos,
              errores
            )
          end
        end
      end

      tiempo = Process.clock_gettime(
        Process::CLOCK_MONOTONIC
      ) - inicio

      puts "=== RESULTADOS #{tipo.upcase} ==="
      puts "Correctos: #{correctos}"
      puts "Errores: #{errores}"
      puts "Tiempo: #{tiempo.round(2)} segundos"

      abort "Indexacion incompleta" unless correctos == total && errores.zero?
    end

    desc "Genera/actualiza los estados en Redis"
    task estado: :environment do
      indexar_regiones_geoportal(Geoportal::Estado)
    end

    desc "Genera/actualiza los municipios en Redis"
    task municipio: :environment do
      indexar_regiones_geoportal(Geoportal::Municipio)
    end

    desc "Genera/actualiza las ANPs en Redis"
    task anp: :environment do
      indexar_regiones_geoportal(Geoportal::Anp)
    end

    desc "Genera/actualiza todas las regiones en Redis"
    task todos: :environment do
      [
        Geoportal::Estado,
        Geoportal::Municipio,
        Geoportal::Anp
      ].each do |modelo|
        indexar_regiones_geoportal(modelo)
      end
    end
  end

  # Todos los rakes del topojson en el geoportal
  namespace :topojson do
    desc "Genera/actualiza los topojson de los estados"
    task estado: :environment do
      geo = GeoAtopo.new
      geo.topojson_por_region('estado')
    end

    desc "Genera/actualiza los topojson de los municipios"
    task municipio: :environment do
      geo = GeoAtopo.new
      geo.topojson_por_region('municipio')
    end

    desc "Genera/actualiza los topojson de las ANPs"
    task anp: :environment do
      geo = GeoAtopo.new
      geo.topojson_por_region('anp')
    end

    desc "Genera/actualiza los topojson de los estados, municipios y ANPs"
    task todos: :environment do
      regiones = %w(estado municipio anp)
      
      regiones.each do |region|
        geo = GeoAtopo.new
        geo.topojson_por_region(region)
      end
    end
  end
  
end
