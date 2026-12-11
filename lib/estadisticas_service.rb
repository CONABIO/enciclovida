# lib/estadisticas_service.rb
class EstadisticasService
  CATEGORIAS_SUPERIORES = [
    1, 2, 4, 7, 9, 13, 27, 31, 35, 39, 44
  ].freeze

  CATEGORIAS_ESPECIES = [19, 50].freeze

  CATEGORIAS_INFERIORES = [
    19, 50, 51, 52, 53, 54, 55, 56
  ].freeze

  CONFIGURACION_CONTEOS = {
    22 => {
      categorias: CATEGORIAS_ESPECIES,
      validas: true,
      distinct: false
    }.freeze,
    2 => {
      categorias: CATEGORIAS_ESPECIES,
      validas: false,
      distinct: true
    }.freeze,
    3 => {
      categorias: CATEGORIAS_INFERIORES,
      validas: false,
      distinct: true
    }.freeze,
    23 => {
      categorias: CATEGORIAS_INFERIORES,
      validas: true,
      distinct: true
    }.freeze
  }.freeze

  def self.consulta_conteos(estadistica_id)
    configuracion = CONFIGURACION_CONTEOS.fetch(estadistica_id) do
      raise ArgumentError, "Estadistica no permitida"
    end

    tabla = Especie.arel_table
    t = tabla.alias('t')
    n = tabla.alias('n')

    id = Especie.primary_key
    categoria = Especie.attribute_alias(:categoria_taxonomica_id)
    ascendentes = Especie.attribute_alias(
      :ancestry_ascendente_obligatorio
    )
    estatus = Especie.attribute_alias(:estatus)

    relacion = Arel::Nodes::NamedFunction.new(
      'FIND_IN_SET',
      [t[id], n[ascendentes]]
    )

    condiciones = relacion.gt(0)
      .and(n[:EstadoRegistro].eq(1))
      .and(n[categoria].in(configuracion[:categorias]))
      .and(t[categoria].in(CATEGORIAS_SUPERIORES))

    if configuracion[:validas]
      condiciones = condiciones.and(n[estatus].eq(2))
    end

    conteo = n[id].count(configuracion[:distinct])

    consulta = Arel::SelectManager.new(t)

    consulta.join(n).on(condiciones)

    consulta.project(
      t[id].as('especie_id'),
      Arel::Nodes::As.new(
        Arel::Nodes.build_quoted(estadistica_id),
        Arel.sql('estadistica_id')
      ),
      conteo.as('conteo')
    )

    consulta.group(t[id])

    consulta
  end

  COLUMNAS_CONTEOS = [
    :especie_id,
    :estadistica_id,
    :conteo,
    :created_at,
    :updated_at
  ].freeze

  CLAUSULA_UPSERT = (
    ' ON DUPLICATE KEY UPDATE '     'conteo = VALUES(conteo), updated_at = NOW()'
  ).freeze

  def self.construye_upsert(consulta, tabla)
    consulta.project(
      Arel::Nodes::NamedFunction.new('NOW', []),
      Arel::Nodes::NamedFunction.new('NOW', [])
    )

    insert = Arel::InsertManager.new
    insert.into(tabla)

    insert.columns.concat(
      COLUMNAS_CONTEOS.map { |columna| tabla[columna] }
    )

    insert.select(consulta.ast)

    insert.to_sql + CLAUSULA_UPSERT
  end

  private_class_method :construye_upsert

  ESTADISTICAS_PROCESADAS = [22, 2, 3, 23].freeze

  # Actualizacion masiva de estadisticas taxonomicas
  def self.actualizar_masivo(eliminar_ceros: false)
    unless [true, false].include?(eliminar_ceros)
      raise ArgumentError, 'eliminar_ceros debe ser booleano'
    end

    stats = {
      filas_afectadas: 0,
      eliminados: 0,
      completadas: [],
      por_estadistica: {}
    }

    inicio = Process.clock_gettime(
      Process::CLOCK_MONOTONIC
    )

    ESTADISTICAS_PROCESADAS.each do |estadistica_id|
      puts "Procesando estadistica #{estadistica_id}..."

      resultado = procesar_estadistica(estadistica_id)

      stats[:filas_afectadas] += resultado[:filas_afectadas]

      stats[:por_estadistica][estadistica_id] = resultado

      stats[:completadas] << estadistica_id

      puts "Filas afectadas: #{resultado[:filas_afectadas]}"
      puts "Tiempo: #{resultado[:segundos]} s"
    end

    if eliminar_ceros
      stats[:eliminados] = elimina_ceros
    end

    stats[:segundos] = (
      Process.clock_gettime(
        Process::CLOCK_MONOTONIC
      ) - inicio
    ).round(3)

    puts "Estadisticas completadas: #{stats[:completadas].inspect}"
    puts "Filas afectadas: #{stats[:filas_afectadas]}"
    puts "Registros eliminados: #{stats[:eliminados]}"
    puts "Tiempo total: #{stats[:segundos]} s"

    stats
  end

  def self.elimina_ceros(modelo = EspecieEstadistica)
    modelo.where(
      estadistica_id: ESTADISTICAS_PROCESADAS,
      conteo: 0
    ).delete_all
  end

  private_class_method :elimina_ceros

  def self.procesar_estadistica(estadistica_id)
    inicio = Process.clock_gettime(
      Process::CLOCK_MONOTONIC
    )

    consulta = consulta_conteos(estadistica_id)

    tabla = EspecieEstadistica.arel_table

    sql = construye_upsert(consulta, tabla)

    afectadas = EspecieEstadistica.with_connection do |conexion|
      conexion.execute(sql)
      conexion.raw_connection.affected_rows
    end

    {
      filas_afectadas: afectadas,
      segundos: (
        Process.clock_gettime(
          Process::CLOCK_MONOTONIC
        ) - inicio
      ).round(3)
    }
  end

  private_class_method :procesar_estadistica
end
