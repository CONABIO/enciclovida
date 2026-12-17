class BusquedaRegion < Busqueda

  attr_accessor :resp, :num_ejemplares

  ESPECIES_POR_PAGINA = 12.freeze
  MAX_ESPECIES_GUIA = 200
  ESPECIES_POR_PAGINA_API = [50, 100, 200]

  FILTROS_URL_PUBLICA = %w[
    tipo_region region_id especie_id nombre
    pagina por_pagina grupo dist edo_cons
    prior ambiente uso forma
  ].freeze

  def self.url_publica(filtros)
    filtros = filtros.stringify_keys.slice(*FILTROS_URL_PUBLICA)

    uri = URI.parse(CONFIG.site_url.to_s)

    unless %w[http https].include?(uri.scheme) && uri.host.present?
      raise ArgumentError, "URL base de EncicloVida invalida"
    end

    uri.path = uri.path.to_s.sub(%r{/+\z}, '') +
               '/explora-por-region'
    uri.query = filtros.to_query.presence
    uri.fragment = nil
    uri.userinfo = nil

    uri.to_s
  end

  def self.limpia_url_publica(url)
    uri = URI.parse(url.to_s)
    filtros = Rack::Utils.parse_nested_query(uri.query.to_s)

    url_publica(filtros)
  rescue URI::InvalidURIError, ArgumentError
    url_publica({})
  end

  def initialize
    self.taxones = []
    self.totales = 0
    self.num_ejemplares = 0
  end

  # Regresa un listado de especies por pagina, de acuerdo a la region y los filtros seleccionados
  def especies
    especies_por_region
    return unless resp[:estatus]
    especies_filtros
    especies_por_pagina
    return unless resp[:estatus]
    asocia_informacion_taxon

    self.resp[:taxones] = taxones
    self.resp[:totales] = totales
    self.resp[:num_ejemplares] = num_ejemplares
    self.resp[:resultados] = nil

    # Para desplegar las flechas de siguiente o anterior
    if totales > 0
      if totales > por_pagina * pagina
        self.resp['carga-siguientes-especies'] = true
      end  
      if pagina > 1
        self.resp['carga-anteriores-especies'] = true
      end  
    end
  end

  # Consulta los querys guardados en cache o los consulta al vuelo
  def especies_por_region
    snib = Geoportal::Snib.new
    snib.params = params
    snib.especies
    self.resp = snib.resp
  end

  # Manda a llamar al modelo lista para la descarga
  def descarga_taxa_excel
    correo = params[:correo]

    unless correo.is_a?(String) &&
           correo.length <= 254 &&
           Usuario::CORREO_REGEX.match?(correo)
      return self.resp = {
        estatus: false,
        msg: 'Favor de verificar el correo'
      }
    end

    columnas = params[:f_desc]

    unless columnas.is_a?(Array) &&
           columnas.any? &&
           columnas.all? { |col| col.is_a?(String) }
      return self.resp = {
        estatus: false,
        msg: 'Favor de seleccionar columnas validas'
      }
    end

    begin
      columnas = Lista.valida_columnas_excel!(columnas)
    rescue ArgumentError
      return self.resp = {
        estatus: false,
        msg: 'Se seleccionaron columnas no permitidas'
      }
    end

    especies_por_region
    return unless resp[:estatus]

    especies_filtros
    especies_por_pagina(especies_excel: true)

    unless resp[:estatus] && totales > 0
      return self.resp = resp.merge(
        estatus: false,
        msg: 'Error en la consulta. Favor de verificar tus filtros'
      )
    end

    lista = Lista.new
    lista.columnas = columnas.join(',')
    lista.formato = 'xlsx'
    lista.cadena_especies = original_url
    lista.usuario_id = 0
    lista.nombre_lista =
      Time.current.strftime("%Y-%m-%d_%H-%M-%S-%L") +
      "_#{SecureRandom.hex(8)}_taxa_EncicloVida"

    unless lista.save
      return self.resp = {
        estatus: false,
        msg: 'No se pudo guardar la solicitud de descarga'
      }
    end

    url_limpia = self.class.limpia_url_publica(original_url)

    job = ExportarListaJob.perform_later(
      lista.id,
      "xlsx",
      {
        region: true,
        correo: correo,
        original_url: url_limpia,
        hash_especies: resp[:resultados]
      }
    )

    unless job && job.successfully_enqueued?
      Rails.logger.warn(
        "Exportacion regional no encolada: lista_id=#{lista.id}, formato=#{lista.formato}"
      )

      return self.resp = {
        estatus: false,
        msg: 'No se pudo encolar la descarga'
      }
    end

    self.resp = resp.merge(
      resultados: nil,
      estatus: true,
      msg: nil
    )
  rescue ActiveJob::EnqueueError, SolidQueue::Job::EnqueueError => e
    Rails.logger.error("Error al encolar Excel: lista_id=#{lista&.id}, error=#{e.class}")

    self.resp = {
      estatus: false,
      msg: 'No se pudo encolar la descarga'
    }
  end

  # Para descargar la informacion de la guia
  def descarga_taxa_pdf
    correo = params[:correo]

    unless correo.is_a?(String) &&
           correo.length <= 254 &&
           Usuario::CORREO_REGEX.match?(correo)
      return self.resp = {
        estatus: false,
        msg: 'Favor de verificar el correo'
      }
    end

    return resp unless prepara_especies_guia

    lista = Lista.new
    lista.formato = 'pdf'
    lista.cadena_especies = original_url
    lista.usuario_id = 0
    lista.nombre_lista =
      Time.current.strftime("%Y-%m-%d_%H-%M-%S-%L") +
      "_#{SecureRandom.hex(8)}_guia_EncicloVida"

    unless lista.save
      return self.resp = {
        estatus: false,
        msg: 'No se pudo guardar la solicitud de la guía'
      }
    end

    job = ExportarListaJob.perform_later(
      lista.id,
      "pdf",
      {
        fecha: Time.current.strftime("%Y-%m-%d"),
        correo: correo,
        original_url: self.class.limpia_url_publica(original_url)
      }
    )

    unless job && job.successfully_enqueued?
      Rails.logger.warn(
        "Exportacion regional no encolada: lista_id=#{lista.id}, formato=#{lista.formato}"
      )

      return self.resp = {
        estatus: false,
        msg: 'No se pudo encolar la generación de la guía'
      }
    end

    self.resp = (resp || {}).merge(estatus: true, msg: nil)
  rescue ActiveJob::EnqueueError, SolidQueue::Job::EnqueueError => e
    Rails.logger.error("Error al encolar guía: lista_id=#{lista&.id}, error=#{e.class}")

    self.resp = {
      estatus: false,
      msg: 'No se pudo encolar la generación de la guía'
    }
  end

  def informacion_descarga_guia
    return resp unless prepara_especies_guia
    asocia_informacion_taxon(especies_guia: true)

    self.resp[:taxones] = taxones
    self.resp[:totales] = totales
    self.resp[:num_ejemplares] = num_ejemplares
    self.resp[:resultados] = nil
    
    # Para armar el titulo de la guia
    self.resp[:titulo_guia] = titulo_guia   
  end

  # Valida que los campos seleccionados sean validos para una posible descarga de guia
  def valida_descarga_guia
    if params[:especie_id].present? || (params[:region_id].present? && (params[:tipo_region].present?))
      self.resp = { estatus: true }
    else
      return self.resp = { estatus: false, msg: 'Se debe escoger un taxón o una región' }  
    end
  end


  private

  # REVISADO: Regresa los resultados de la busqueda avanzada
  def prepara_especies_guia
    valida_descarga_guia
    return false unless resp[:estatus]

    if params[:tipo_region].present? &&
       !%w[estado municipio anp].include?(params[:tipo_region])
      self.resp = {
        estatus: false,
        msg: 'Tipo de region no permitido para guias'
      }
      return false
    end

    especies_por_region
    return false unless resp[:estatus]

    especies_filtros
    especies_por_pagina(especies_guia: true)
    return false unless resp[:estatus]

    unless totales.between?(1, MAX_ESPECIES_GUIA)
      self.resp = {
        estatus: false,
        msg: 'La guia debe contener entre 1 y 200 especies'
      }
      return false
    end

    true
  end

  def especies_filtros
    return unless tiene_filtros?
    catalogo_id = Scat.arel_table[
      Scat.attribute_alias(:catalogo_id)
    ]

    self.taxones = Especie
      .select(:id, catalogo_id.as('catalogo_id'))
      .joins(:scat)
      .distinct
    por_especie_id
    por_nombre
    #estatus
    #solo_publicos
    estado_conservacion
    tipo_distribucion
    uso
    formas_crecimiento
    ambiente

    #return unless por_id_o_nombre
    #categoria_por_nivel
  end
  
  # Por si escribio un nombre pero no lo selecciono de la lista de redis
  def por_nombre
    return unless (params[:nombre].present? && params[:especie_id].blank?)
    self.taxones = taxones.caso_nombre_comun_y_cientifico(params[:nombre].strip).left_joins(:adicional, :nombres_comunes)
  end

  # REVISADO: Saca los hijos de las categorias taxonomica que especifico , de acuerdo con el especie_id que escogio
  def por_especie_id
    return unless params[:especie_id].present?
    valor = params[:especie_id]

    unless (valor.is_a?(String) || valor.is_a?(Integer)) &&
           valor.to_s.match?(/\A[0-9]+\z/) &&
           valor.to_i.between?(1, 2_147_483_647)
      self.taxon = nil
      self.taxones = taxones.none
      return
    end

    self.taxon = Especie.find_by(id: valor.to_i)

    unless taxon
      self.taxones = taxones.none
      return
    end
    
    if taxon.especie_o_inferior?  # Manda directo el taxon
      self.taxones = taxones.where(id: taxon.id)
    else  # Aplica el query para los descendientes
      ascendentes = Especie.arel_table[
        Especie.attribute_alias(:ancestry_ascendente_directo)
      ]

      self.taxones = taxones.where(
        ascendentes.matches("%,#{taxon.id},%")
      )

      # Se limita la busqueda al rango de categorias taxonomicas de acuerdo al nivel
      categoria = CategoriaTaxonomica.arel_table[
        CategoriaTaxonomica.attribute_alias(:nombre_categoria_taxonomica)
      ]

      self.taxones = taxones
        .joins(:categoria_taxonomica)
        .where(categoria.in(["especie"]))
    end
  end

  # Asocia la información a desplegar en la vista, iterando los resultados
  def asocia_informacion_taxon(opc={})
    self.taxones = []
    return unless (resp[:resultados].present? && resp[:resultados].any?)
    catalogo_id = Scat.arel_table[
      Scat.attribute_alias(:catalogo_id)
    ]

    especies = Especie
      .select_basico
      .select(catalogo_id.as('catalogo_id'))
      .joins(:categoria_taxonomica, :adicional, :scat)
      .where(catalogo_id.in(resp[:resultados].keys))

    if opc[:especies_guia]
      especies = especies.includes(:catalogos, :tipos_distribuciones).order(ancestry_ascendente_directo: :desc)
    end

    especies.each do |especie|
      if opc[:especies_guia]
        cat_riesgo = asocia_cat_riesgo(especie)
        tipo_dist = asocia_tipo_dist(especie)
        self.taxones << { especie: especie, nregistros: resp[:resultados][especie.catalogo_id], cat_riesgo: cat_riesgo, tipo_dist: tipo_dist }
      else
        self.taxones << { especie: especie, nregistros: resp[:resultados][especie.catalogo_id] }
      end
    end

    if opc[:especies_guia].nil?
      self.taxones = taxones.sort_by{ |t| t[:nregistros] }.reverse
    end
  end

  # Regresa true or false
  def tiene_filtros?
    return true if params[:especie_id].present? ||
                   params[:nombre].present?

    %i[grupo dist edo_cons prior uso ambiente forma].any? do |clave|
      params[clave].present?
    end
  end

  # Devuelve las especies de acuerdo al numero de pagina y por pagina definido
  def entero_paginacion(valor)
    return nil unless valor.is_a?(String) || valor.is_a?(Integer)
    return nil unless valor.to_s.match?(/\A[0-9]{1,10}\z/)

    valor.to_i
  end

  def especies_por_pagina(opc={})
    return unless resp[:estatus]
    valor_pagina = params[:pagina]
    valor_limite = params[:por_pagina]

    self.pagina = valor_pagina.nil? ? 1 :
      entero_paginacion(valor_pagina)

    self.por_pagina = valor_limite.nil? ? ESPECIES_POR_PAGINA :
      entero_paginacion(valor_limite)

    permitidos = [ESPECIES_POR_PAGINA, *ESPECIES_POR_PAGINA_API]

    unless pagina&.between?(1, 10_000) &&
           permitidos.include?(por_pagina)
      self.totales = 0
      self.num_ejemplares = 0
      self.resp = {
        estatus: false,
        resultados: {},
        msg: 'Parametros de paginacion invalidos'
      }
      return
    end
    offset = (pagina-1)*por_pagina
    limit = (pagina*por_pagina)-1

    if tiene_filtros?
      catalogo_id = Scat.arel_table[
        Scat.attribute_alias(:catalogo_id)
      ]

      ids = taxones.pluck(
        Especie.arel_table[Especie.primary_key],
        catalogo_id.as('catalogo_id')
      ).map(&:last) & resp[:resultados].keys
      idcats = ids.map{ |id| [id, resp[:resultados][id]] }.sort_by(&:last).reverse
    else  # es la primera pagina
      idcats = resp[:resultados].to_a
    end
    
    self.totales = idcats.length
    self.num_ejemplares = idcats.sum {|r| r[1] }
    
    if totales > 0
      if opc[:especies_excel] || opc[:especies_guia]
        self.resp[:resultados] = idcats.to_h
      else
        self.resp[:resultados] = (idcats[offset..limit] || []).to_h
      end
    else
      self.resp[:resultados] = {}
    end
  end

  # Establece el titulo de acuerdo a la seleccion
  def titulo_guia
    titulo = ["Guía de especies", "A nivel nacional"]

    if params[:especie_id].present?
      especie = Especie.find(params[:especie_id])

      nombre = especie.adicional&.nombre_comun_principal.presence ||
               especie.nombre_cientifico

      titulo[0] = "Guía de #{nombre}"
    end

    if params[:tipo_region].present? && params[:region_id].present?
      regiones = {
        "anp" => [Geoportal::Anp, "ANP"],
        "municipio" => [Geoportal::Municipio, "Municipio"],
        "estado" => [Geoportal::Estado, "Estado"]
      }

      configuracion = regiones[params[:tipo_region]]

      unless configuracion
        raise ArgumentError, "Tipo de region no permitido"
      end

      modelo, prefijo = configuracion

      region = modelo.campos_min.find(params[:region_id])

      titulo[1] = "#{prefijo} #{region.nombre_publico}"
    end

    titulo
  end

  # Asocia las categorias de riesgo y comercio int solo para la guia de especie
  def asocia_cat_riesgo(especie)
    cat_riesgo = []
    
    especie.catalogos.each do |cat|
      if [2,4].include?(cat.nivel1) && !(Catalogo::EVALUACION + Catalogo::AMBIENTE_EQUIV_MARINO + ["Riesgo bajo (LR): Dependiente de conservación (cd)"]).include?(cat.descripcion)
        cat_riesgo << cat.descripcion.estandariza
      end
    end

    cat_riesgo.uniq
  end

  # Asocia el tipo de distribucion solo para la guia de especie
  def asocia_tipo_dist(especie)
    tipo_dist = []
    
    especie.tipos_distribuciones.each do |dist|
      if TipoDistribucion::DISTRIBUCIONES_VISTA_GENERAL.include?(dist.descripcion)
        tipo_dist << dist.descripcion.estandariza
      end
    end

    tipo_dist.uniq!

    if tipo_dist.include?('endemica') && tipo_dist.include?('nativa')
      tipo_dist.delete('nativa')
    end

    tipo_dist
  end  

end
