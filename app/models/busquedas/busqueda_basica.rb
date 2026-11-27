class BusquedaBasica < Busqueda

  attr_accessor :fuzzy_match

  # REVISADO: Regresa la busqueda basica
  def resultados_basica
    paginado_y_offset
    estatus
    solo_publicos
    solo_vivos
    solo_categoria

    taxones_filtrados = taxones

    return unless por_id_o_nombre(incluir_nombres_comunes: false)
    conteo_por_categoria_taxonomica

    if pagina == 1 && params[:solo_categoria].blank? && formato != 'xlsx'
      self.totales = por_categoria.sum { |cat| cat[:cuantos].to_i }
    else
      dame_totales
    end

    resultados

    if totales == 0 &&
      pagina == 1 &&
      params[:solo_categoria].blank? &&
      params[:nombre].present? &&
      params[:id].blank? &&
      params[:id_gi].blank?

      resultados_fuzzy_match(taxones_filtrados)
    end
  end

  # Devuelve los resultados de una busqueda normal
  def resultados
    self.taxones = taxones.select_basico

    if params[:nombre].present? &&
      params[:id].blank? &&
      params[:id_gi].blank? &&
      formato != 'xlsx'

      self.taxones = taxones.order(
        Arel.sql(orden_por_relevancia(params[:nombre].strip))
      )
    end

    self.taxones = taxones.order(:nombre_cientifico, :id)

    return if formato == 'xlsx'

    self.taxones = taxones.offset(offset).limit(por_pagina)

    if params[:id].blank? && params[:nombre].present?
      taxones.each do |t|
        t.cual_nombre_comun_coincidio(params[:nombre])
      end
    end
  end

  # Si no hubo resultados, buscamos coincidencias aproximadas
  def resultados_fuzzy_match(taxones_filtrados)
    nombre_buscado = params[:nombre].strip
    nombre_normalizado = normaliza_nombre_fuzzy(nombre_buscado)

    ids_comun = FUZZY_NOM_COM.find(
      nombre_buscado,
      CONFIG.limit_fuzzy
    ).map { |n| id_referencia_a_nombre_comun(n.first) }.compact.uniq

    ids_cientifico = FUZZY_NOM_CIEN.find(
      nombre_buscado,
      CONFIG.limit_fuzzy
    ).map(&:first).compact.uniq

    ids_totales = (ids_comun + ids_cientifico).uniq

    if ids_totales.empty?
      self.taxones = Especie.none
      self.totales = 0
      return
    end

    candidatos = taxones_filtrados
      .select_basico
      .where(id: ids_totales)
      .distinct
      .includes(:nombres_comunes)
      .to_a

    candidatos_ordenados = candidatos.sort_by do |taxon|
      nombre_principal = taxon.nombre_comun_principal
      nombres = [
        {
          nombre: taxon.nombre_cientifico,
          prioridad: 0,
          cientifico: true
        }
      ]
      taxon.nombres_comunes.each do |nc|
        nombres << {
          nombre: nc.nombre_comun,
          prioridad: nc.lengua.to_s.estandariza == 'espanol' ? 0 : 1
        }
      end

      if nombre_principal.present?
        nombres << {
          nombre: nombre_principal,
          prioridad: 1
        }
      end

      if taxon.nombres_comunes_adicionales.present?
        taxon.nombres_comunes_adicionales.split(',').each do |nombre|
          nombres << {
            nombre: nombre.strip,
            prioridad: 2
          }
        end
      end

      coincidencias = nombres.filter_map do |datos|
        normalizado = normaliza_nombre_fuzzy(datos[:nombre])
        next if normalizado.blank?

        {
          nombre: datos[:nombre],
          cientifico: datos[:cientifico] == true,
          distancia: Levenshtein.distance(
            nombre_normalizado,
            normalizado
          ),
          prioridad: datos[:prioridad],
          principal: normalizado ==
            normaliza_nombre_fuzzy(nombre_principal)
        }
      end

      mejor = coincidencias.min_by do |datos|
        [
          datos[:distancia],
          datos[:prioridad],
          datos[:principal] ? 0 : 1,
          normaliza_nombre_fuzzy(datos[:nombre])
        ]
      end

      if mejor && mejor[:distancia] <= 2 && !mejor[:cientifico]
        taxon.x_nombre_comun_principal = mejor[:nombre]
      end

      [
        mejor ? mejor[:distancia] : Float::INFINITY,
        mejor ? mejor[:prioridad] : 3,
        mejor && mejor[:principal] ? 0 : 1,
        normaliza_nombre_fuzzy(taxon.nombre_cientifico),
        taxon.id
      ]
    end

    self.totales = candidatos_ordenados.length
    self.taxones = candidatos_ordenados.first(por_pagina)

    self.fuzzy_match =
      '¿Quizás quiso decir algunos de los siguientes taxones?' if totales > 0
  end

  private

  def orden_por_relevancia(nombre)
    cientifico = "#{Especie.table_name}.TaxonCompleto"
    principal = "#{Adicional.table_name}.nombre_comun_principal"

    prefijo = "#{Especie.sanitize_sql_like(nombre)}%"

    Especie.sanitize_sql_array([
      "CASE
        WHEN LOWER(#{cientifico}) = LOWER(?) THEN 1
        WHEN LOWER(#{principal}) = LOWER(?) THEN 2
        WHEN LOWER(#{cientifico}) LIKE LOWER(?) THEN 3
        WHEN LOWER(#{principal}) LIKE LOWER(?) THEN 4
        ELSE 5
      END",
      nombre,
      nombre,
      prefijo,
      prefijo
    ])
  end

  def normaliza_nombre_fuzzy(nombre)
    I18n.transliterate(nombre.to_s.limpia)
      .downcase
      .squish
  end

end
