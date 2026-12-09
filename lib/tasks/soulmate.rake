namespace :soulmate do
  desc "Reconstruye el indice local de taxones en Redis"
  task reindex: :environment do
    abort "Solo permitido en desarrollo" unless Rails.env.development?

    STDOUT.sync = true

    batch_size = Integer(ENV.fetch("BATCH_SIZE", "500"))
    limit = Integer(ENV.fetch("LIMIT", "0"))
    start_id = Integer(ENV.fetch("START_ID", "0"))

    abort "BATCH_SIZE invalido" unless batch_size.between?(1, 5000)
    abort "LIMIT invalido" if limit.negative?
    abort "START_ID invalido" if start_id.negative?

    scope = Especie.where(EstadoRegistro: 1)
    scope = scope.where(
      Especie.arel_table[Especie.primary_key].gteq(start_id)
    )

    total = scope.count

    if limit.positive?
      scope = scope.limit(limit)
      total = [total, limit].min
    end

    correctos = 0
    errores = 0
    ultimo_id = nil

    inicio = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    ruta_log = Rails.root.join(
      "log",
      "soulmate_reindex_#{Time.current.strftime('%Y%m%d_%H%M%S')}.log"
    )

    puts "=== REINDEXACION SOULMATE ==="
    puts "Ambiente: #{Rails.env}"
    puts "Total: #{total}"
    puts "Lote: #{batch_size}"
    puts "ID inicial: #{start_id}"
    puts "Log: #{ruta_log}"

    File.open(ruta_log, "a") do |log|
      log.sync = true

      scope.find_each(batch_size: batch_size) do |taxon|
        begin
          ActiveRecord::Base.while_preventing_writes do
            taxon.guarda_redis(
              solo_local: true,
              sin_visita: true,
              borrar_previos: false
            )
          end

          correctos += 1

        rescue StandardError => error
          errores += 1

          mensaje = "[ERROR] ID=#{taxon.id} " \
                    "#{taxon.nombre_cientifico}: " \
                    "#{error.class}: #{error.message}"

          puts mensaje
          log.puts mensaje
          log.puts error.backtrace.first(10)

        end

        ultimo_id = taxon.id
        procesados = correctos + errores

        if (procesados % 1000).zero? || procesados == total
          tiempo = Process.clock_gettime(
            Process::CLOCK_MONOTONIC
          ) - inicio

          velocidad = procesados / [tiempo, 0.001].max
          porcentaje = procesados * 100.0 / [total, 1].max
          restante = (total - procesados) / velocidad

          mensaje = format(
            "%d/%d (%.2f%%) | %.2f taxones/s | " \
            "Restante: %.1f min | Errores: %d | ID: %s",
            procesados,
            total,
            porcentaje,
            velocidad,
            restante / 60,
            errores,
            ultimo_id
          )

          puts mensaje
          log.puts mensaje
        end
      end

      tiempo = Process.clock_gettime(
        Process::CLOCK_MONOTONIC
      ) - inicio

      resumen = [
        "=== RESULTADOS ===",
        "Correctos: #{correctos}",
        "Errores: #{errores}",
        "Tiempo: #{tiempo.round(2)} segundos",
        "Ultimo ID: #{ultimo_id}",
        "Log: #{ruta_log}"
      ].join("\n")

      puts resumen
      log.puts resumen
    end

    abort "Indexacion finalizada con errores" if errores.positive?
  end
end
