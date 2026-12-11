class Busqueda
  attr_accessor :params, :taxones, :totales, :por_categoria, :es_cientifico, :original_url, :formato,
                :pagina, :por_pagina, :offset, :taxon, :estadisticas

  POR_PAGINA = [50, 100, 200]
  POR_PAGINA_PREDETERMINADO = POR_PAGINA.first

  NIVEL_CATEGORIAS = [
      ['inferior o igual a', '>='],
      ['inferior a', '>'],
      ['igual a', '='],
      ['superior o igual a', '<='],
      ['superior a', '<']
  ]

  GRUPOS_REINOS = %w(Animalia Plantae Fungi Prokaryotae Protoctista)
  GRUPOS_ANIMALES = %w(Mammalia Aves Reptilia Amphibia Actinopteri Petromyzontidae Myxini Elasmobranchii 
Arachnida Insecta Mollusca Crustacea Annelida Myriapoda Echinodermata Cnidaria Porifera)
  GRUPOS_PLANTAS_Y_HONGOS = %w(Fungi Bryophyta Anthocerotophyta Polypodiidae Pinidae Cycadidae Lilianae Magnoliidae)
  
  BUSCADORES = {
		  clasificacion: {url: "/explora-por-clasificacion", nombre: "Clasificación", descripcion: "¡Explora toda la clasificación taxonómica desde reinos hasta especies!"},
		  region: {url: "/explora-por-region", nombre: "Región", descripcion: "Realiza búsquedas de especies por estados, municipios o áreas naturales protegidas, genera y descarga <br> ¡tu propia guía de especies!"},
		  usos: {url: "/busquedas/resultados?utf8=%E2%9C%93&nombre=&busqueda=avanzada&id=&uso%5B%5D=11-4-0-0-0-0-0&uso%5B%5D=11-16-0-0-0-0-0&uso%5B%5D=11-5-0-0-0-0-0&uso%5B%5D=11-40-1-0-0-0-0&uso%5B%5D=11-40-2-0-0-0-0&uso%5B%5D=11-8-0-0-0-0-0&uso%5B%5D=11-47-0-0-0-0-0&uso%5B%5D=11-9-0-0-0-0-0&uso%5B%5D=11-10-0-0-0-0-0&uso%5B%5D=11-11-0-0-0-0-0&uso%5B%5D=11-13-0-0-0-0-0&uso%5B%5D=11-15-0-0-0-0-0&uso%5B%5D=11-14-0-0-0-0-0&uso%5B%5D=25-1-0-0-0-0-0&por_pagina=50&commit=", nombre: "Usos y Agrobiodiversidad", descripcion: "¡Descubre las especies agrupadas por el uso que tienen!"},
		  "en-riesgo" => {url: "/busquedas/resultados?utf8=%E2%9C%93&nombre=&busqueda=avanzada&id=&edo_cons%5B%5D=16&edo_cons%5B%5D=14&edo_cons%5B%5D=15&edo_cons%5B%5D=17&edo_cons%5B%5D=25&edo_cons%5B%5D=26&edo_cons%5B%5D=27&edo_cons%5B%5D=28&edo_cons%5B%5D=29&edo_cons%5B%5D=1102&edo_cons%5B%5D=1103&edo_cons%5B%5D=1104&edo_cons%5B%5D=22&edo_cons%5B%5D=23&edo_cons%5B%5D=24&por_pagina=50&commit=", nombre: "En riesgo", descripcion: "Navega por las especies que tienen asociada alguna categoría de riesgo tanto nacional como internacional"},
		  distribucion: {url: "/busquedas/resultados?utf8=%E2%9C%93&nombre=&busqueda=avanzada&id=&dist%5B%5D=3&dist%5B%5D=7&dist%5B%5D=10&dist%5B%5D=6&por_pagina=50&commit=", nombre: "Distribución", descripcion: "Ubica las especies de acuerdo a su tipo de distribución: endémica, nativa, exótica o exótica invasora"},
		  "exotica-invasora" => {url: "/exoticas-invasoras", nombre: "Exóticas invasoras", descripcion: "¡Conoce las especies exóticas invasoras en el país!"},
		  "peces-mariscos-comerciales" => {url: "/peces", nombre: "Consumo marino responsable", descripcion: "¡Informate con el semáforo de consumo responsable acerca de pesquerías sustentables y sus criterios de pesca!"},
		  avanzada: {url: "/avanzada", nombre: "Avanzada", descripcion: "Combina junto a los criterios de búsqueda anteriores criterios tales como: tipo de ambiente, distribución reportada en literatura y grupo icónico"} }
  
  # REVISADO: Inicializa los objetos busqueda
  def initialize
    self.taxones = Especie.left_joins(:categoria_taxonomica, :adicional, :scat).distinct
    self.totales = 0
  end

  # REVISADO: Filtros de tipos de distribucion

  # Valida identificadores numericos de los filtros de busqueda.
  def normaliza_ids_filtro(valores)
    return [] if valores.nil? || valores == []
    return nil unless valores.is_a?(Array)

    ids = []

    valores.each do |valor|
      next if valor.nil? || valor == ''

      return nil unless valor.is_a?(String) || valor.is_a?(Integer)
      return nil unless valor.to_s.match?(/\A[0-9]+\z/)

      id = valor.to_i
      return nil unless id.positive? && id <= 2_147_483_647

      ids << id
    end

    ids.uniq
  end
  private :normaliza_ids_filtro

  def tipo_distribucion
    ids = normaliza_ids_filtro(params[:dist])
    return self.taxones = taxones.none if ids.nil?

    if ids.any?
      columna = TipoDistribucion.arel_table[
        TipoDistribucion.attribute_alias(:id)
      ]

      self.taxones = taxones.left_joins(:tipos_distribuciones)
                           .where(columna.in(ids))
    end
  end

  # Para el select de usos
  def uso
    filtra_niveles_catalogo(params[:uso])
  end

  # Para el select de formas de crecimiento
  def formas_crecimiento
    filtra_niveles_catalogo(params[:forma])
  end

  # Construye filtros jerarquicos mediante consultas parametrizadas
  def filtra_niveles_catalogo(valores)
    return if valores.blank?

    unless valores.is_a?(Array)
      self.taxones = taxones.none
      return
    end

    tabla = Catalogo.arel_table

    columnas = %i[
      nivel1 nivel2 nivel3 nivel4
      nivel5 nivel6 nivel7
    ].map do |atributo|
      tabla[Catalogo.attribute_alias(atributo)]
    end

    condiciones = []

    valores.each do |valor|
      unless valor.is_a?(String) &&
             valor.match?(/\A[0-9]+(?:-[0-9]+){0,6}\z/)
        self.taxones = taxones.none
        return
      end

      niveles = valor.split('-').map(&:to_i)
      niveles = niveles.take_while(&:positive?)

      if niveles.empty?
        self.taxones = taxones.none
        return
      end

      filtros = niveles.each_with_index.map do |nivel, indice|
        columnas.fetch(indice).eq(nivel)
      end

      condiciones << filtros.reduce do |acumulado, filtro|
        acumulado.and(filtro)
      end
    end

    condicion = condiciones.reduce do |acumulado, filtro|
      acumulado.or(filtro)
    end

    self.taxones = taxones.left_joins(:catalogos)
                         .where(condicion)
  end

  private :filtra_niveles_catalogo

  # Para el select de ambiente
  def ambiente
    ids = normaliza_ids_filtro(params[:ambiente])
    return self.taxones = taxones.none if ids.nil?

    if ids.any?
      columna = Catalogo.arel_table[
        Catalogo.attribute_alias(:id)
      ]

      self.taxones = taxones.left_joins(:catalogos)
                           .where(columna.in(ids))
    end
  end

  # Para el select de las regiones (estados y ecorregiones marinas)
  def region
    ids = normaliza_ids_filtro(params[:reg])
    return self.taxones = taxones.none if ids.nil?

    if ids.any?
      columna = EspecieRegion.arel_table[
        EspecieRegion.attribute_alias(:region_id)
      ]

      self.taxones = taxones.left_joins(:especies_regiones)
                           .where(columna.in(ids))
    end
  end

  def busca_estadisticas
    return unless params[:controller]=='estadisticas'

    case params["tipoResultado"]
    when 'mayorCero'
      conteo = '>'
    when 'cero'
      conteo = '='
    when 'mayorIgualCero'
      conteo = '>='
    else
      conteo = '>'
    end

    # Si se definieron las estadísticas
    estadisticas_a_mostrar = if params["showEstadisticas"].present?
                               params["showEstadisticas"]
                             else
                               Estadistica::ESTADISTICAS_A_MOSTRAR
                             end

    # Extraer los taxones en hash
    self.taxones = taxones.conteo_estadisticas(estadisticas_a_mostrar, conteo)
    resultados = taxones.select('estadistica_id, descripcion_estadistica, COUNT(estadistica_id) AS conteo').group(:estadistica_id, :descripcion_estadistica)

    self.estadisticas = resultados.map{ |e| { e.estadistica_id => { nombre_estadistica: e.descripcion_estadistica, conteo: e.conteo }}}
    self.totales = taxones.count
  end

  # REVISADO: filtros de categorias de riesgo, nivel de prioridad
  def estado_conservacion
    estados = normaliza_ids_filtro(params[:edo_cons])
    prioridades = normaliza_ids_filtro(params[:prior])

    return self.taxones = taxones.none if estados.nil? || prioridades.nil?

    catalogos = (estados + prioridades).uniq

    if catalogos.any?
      columna = Catalogo.arel_table[
        Catalogo.attribute_alias(:id)
      ]

      self.taxones = taxones.left_joins(:catalogos)
                           .where(columna.in(catalogos))
    end
  end

  # REVISADO: Por si selecciono un grupo iconico, eligio del autocomplete un taxon o escribio un nombre
  def por_id_o_nombre(incluir_nombres_comunes: true)
    if params[:id].present? || params[:id_gi].present?  # Tiene mas importancia si escogio por id
      begin
        self.taxon = Especie.find(params[:id].present? ? params[:id] : params[:id_gi])
        true
      rescue
        self.taxones = Especie.none
        false
      end
    elsif params[:nombre].present?
      self.taxones = taxones.caso_nombre_comun_y_cientifico(params[:nombre].strip)
      self.taxones = taxones.left_joins(:nombres_comunes) if incluir_nombres_comunes
      true
    else  # Si no esta presente que siga con el flujo del programa
      true
    end
  end

  # REVISADO: Los resultados por categoria taxonomica de acuerdo a las pestañas
  def conteo_por_categoria_taxonomica
    return unless pagina == 1 &&
                  params[:solo_categoria].blank? &&
                  formato != 'xlsx'

    categoria = CategoriaTaxonomica.arel_table
    especie = Especie.arel_table

    id = categoria[CategoriaTaxonomica.primary_key]
    nombre = categoria[
      CategoriaTaxonomica.attribute_alias(:nombre_categoria_taxonomica)
    ]
    nivel2 = categoria[
      CategoriaTaxonomica.attribute_alias(:nivel2)
    ]
    id_especie = especie[Especie.primary_key]

    por_categoria = taxones
      .select(
        id.minimum.as(Especie.attribute_alias(:categoria_taxonomica_id)),
        nombre.as('nombre_categoria_taxonomica'),
        id_especie.count(true).as('cuantos'),
        nivel2.minimum.as('nivel2')
      )
      .group(nombre)
      .order(nombre.asc)

    self.por_categoria = por_categoria.map do |cat|
      {
        nombre_categoria_taxonomica: cat.nombre_categoria_taxonomica,
        cuantos: cat.cuantos,
        url: "#{original_url}&solo_categoria=#{cat.categoria_taxonomica_id}",
        categoria_taxonomica_id: cat.categoria_taxonomica_id,
        nivel2: cat.nivel2
      }
    end
  end

  # REVISADO: Solo la categoria que escogi, en caso de haber escogido una pestaña en especifico
  def solo_categoria
    return if params[:solo_categoria].blank?

    categoria = CategoriaTaxonomica.find_by(id: params[:solo_categoria])

    unless categoria
      self.taxones = taxones.none
      return
    end

    ids = CategoriaTaxonomica
      .where(nombre_categoria_taxonomica: categoria.nombre_categoria_taxonomica)
      .select(:id)

    self.taxones = taxones.where(
      CategoriaTaxonomica.table_name => {
        CategoriaTaxonomica.primary_key => ids
      }
    )
  end

  # REVISADO: Pone el estatus de acuerdo a la vista
  def estatus
    if es_cientifico
      self.taxones = taxones.where(estatus: params[:estatus]) if params[:estatus].present? && params[:estatus].length > 0
    else  # En la vista general solo el valido
      self.taxones = taxones.where(estatus: 2)
    end
  end

  # REVISADO: Condicion para regresar solo los taxones publicos
  def solo_publicos
    columna = Scat.arel_table[
      Scat.attribute_alias(:publico)
    ]

    self.taxones = taxones.where(columna.eq(1))
  end
  #revisa qUe solo regrese solo taxones vivos
  def solo_vivos
    columna = Nombre.arel_table[
      Nombre.attribute_alias(:estado_registro)
    ]

    self.taxones = taxones.where(columna.eq(1))
  end

  # REVISADO: ALgunos valores como el offset, pagina y por pagina
  def paginado_y_offset
    self.pagina = (params[:pagina] || 1).to_i
    self.por_pagina = params[:por_pagina].present? ? params[:por_pagina].to_i : POR_PAGINA_PREDETERMINADO
    self.offset = (pagina-1)*por_pagina
  end

  # REVISADO: Por si carga la pagina de un inicio, o es una descarga
  def dame_totales
    if (pagina == 1 && params[:solo_categoria].blank?) || formato == 'xlsx'
      self.totales = taxones.count
    end
  end


  protected

  # REVISADO: Regresa el ID de la centralizacion de acuerdo a uin nombre comun dado
  def id_referencia_a_nombre_comun(id_referencia)
    referencia = id_referencia.to_s

    return nil unless referencia.match?(/\A1\d{9}\z/)

    id_taxon = referencia[1, 6].to_i
    numero_nombre = referencia[7, 3].to_i

    return nil if id_taxon.zero? || numero_nombre.zero?

    id_taxon
  end
end
