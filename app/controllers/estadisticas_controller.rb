class EstadisticasController < ApplicationController

  before_action :valida_parametros_estadisticas, only: :show

  layout 'estadisticas'
  before_action :cache_filtros_ev, only: [:show]

  def show
    # Por si no coincidio nada
    @taxones = Especie.none
    # El tipo de filtro que se va a utilizar
    resultados_avanzada_estadistica
  end

  # Obtiene todas las estadisticas existentes > 0
  def get_statistics
    @estadisticas = {}
    #Extraer el nombre e id de todas las estadisticas existentes para buscar el total de todas las especies
    Estadistica.all.each do |estadistica|
      # Saltar estadísticas que ya no se usan
      next if Estadistica::ESTADISTICAS_QUE_NO.index(estadistica.id)
      @estadisticas[estadistica.id] = {
          'nombre_estadistica': estadistica.descripcion_estadistica,
          'conteo': EspecieEstadistica
              .where(estadistica_id: estadistica.id)
              .where(EspecieEstadistica.arel_table[:conteo].gt(0))
              .count
      }
    end
    @totales_estadisticas = build_json_to_statics(@estadisticas)
    @estadisticas
  end

  def filtros_estadisticas
    @resultados = {}
    @resultados = get_statistics
    render json: build_json_to_statics(@resultados)
  end

  private

  # Los filtros de la busqueda avanzada y de los resultados

  def resultados_avanzada_estadistica

    busqueda = BusquedaAvanzada.new
    busqueda.params = params
    busqueda.es_cientifico = I18n.locale.to_s == 'es-cientifico' ? true : false
    busqueda.original_url = request.original_url
    busqueda.formato = request.format.symbol.to_s
    busqueda.resultados_avanzada


    @totales = busqueda.totales
    # No se requiere
    @taxones = busqueda.taxones

    response.headers['x-total-entries'] = @totales.to_s
    @totales_estadisticas = build_json_to_statics(busqueda.estadisticas)

    respond_to do |format|
      set_filtros
      format.html { render action: 'show' }
    end
  end


  def set_filtros
    @setParams = {}

    escalares = %i[id nombre por_pagina tipoResultado]
    arreglos = %i[edo_cons dist prior estatus showEstadisticas]

    escalares.each do |clave|
      valor = params[clave]
      @setParams[clave.to_s] = valor if valor.present?
    end

    arreglos.each do |clave|
      valores = params[clave]
      next unless valores.is_a?(Array)

      valores = valores.reject(&:blank?).map(&:to_s)
      @setParams[clave.to_s] = valores if valores.any?
    end
  end

  # Método para construir un JSON que pueda interpretar el generador de gráficas estadisticas.js
  def build_json_to_statics(datos)

    # Árbol de estadísticas
    estadisticas = []

    multimedia = agrega_hijo(estadisticas, "Multimedia")
    fichas = agrega_hijo(estadisticas, "Fichas")
    nombres_c = agrega_hijo(estadisticas, "Nombres comunes")
    obser = agrega_hijo(estadisticas, "Observaciones")
    ejemp = agrega_hijo(estadisticas, "Ejemplares")
    mapas = agrega_hijo(estadisticas, "Mapas")
    n_espe = agrega_hijo(estadisticas, "Número especies")
    visit = agrega_hijo(estadisticas, "Visitas")
    otros = agrega_hijo(estadisticas, "Otros")

    registros = case datos
                when Hash
                  datos.values
                when Array
                  datos.flat_map(&:values)
                when NilClass
                  []
                else
                  raise ArgumentError, 'Formato de estadisticas invalido'
                end

    registros.each do |dato|
      estd = dato[:nombre_estadistica]

      if estd.include?('Fotos') || estd.include?('Audio') || estd.include?('Videos')
        if estd.include?('Fotos')
          foto = agrega_hijo(multimedia[:children], "Fotos")
          agrega_valor(foto, dato)
        elsif estd.include?('Audio')
          audio = agrega_hijo(multimedia[:children], "Audios")
          agrega_valor(audio, dato)
        elsif estd.include?('Videos')
          video = agrega_hijo(multimedia[:children], "Videos")
          agrega_valor(video, dato)
        end
      elsif estd.include?('Fichas')
        agrega_valor(fichas, dato)
      elsif estd.include?('Nombres comunes')
        agrega_valor(nombres_c, dato)
      elsif estd.include?('Observaciones')
        agrega_valor(obser, dato)
      elsif estd.include?('Ejemplares')
        agrega_valor(ejemp, dato)
      elsif estd.include?('Mapas')
        agrega_valor(mapas, dato)
      elsif estd.include?('Número')
        agrega_valor(n_espe, dato)
      elsif estd.include?('Visitas')
        agrega_valor(visit, dato)
      else
        agrega_valor(otros, dato)
      end
    end

    root_est = {'name': "Estadísticas CONABIO", 'children': estadisticas}
    root_est.to_json
  end

  # Método para construir un json aceptable para el generador de gráficas: Agrega subcomponentes a componente
  def agrega_hijo(padre, name)
    # Si ya existe, solo devolverlo
    if pdre = padre.find {|x| x[:name] == name}
      hijo = pdre
    else
      # Si no existe el nuevo hijo, agregarlo
      hijo = {'name': name, 'children': []}
      padre.append(hijo)
    end
    hijo
  end

  # Método para construir un json aceptable para el generador de gráficas: Agrega el valor de cada componente
  def agrega_valor(padre, dato)
    # Si el nombre del dato, contiene un '-', dividirlo
    if dato[:nombre_estadistica].include?('-')
      nombres = dato[:nombre_estadistica].split("-", 2)
      valor = agrega_hijo(padre[:children], nombres[0])
      valor[:children].append("name": nombres[1], "size": dato[:conteo])
    else
      padre[:children].append("name": (dato[:nombre_estadistica].gsub("#{padre[:name]} ","").gsub("de ","").gsub("en ","").gsub("el ","")), "size": dato[:conteo])
    end
    padre
  end


  def valida_parametros_estadisticas
    filtros_ids = %i[
      dist edo_cons prior showEstadisticas ambiente reg
    ]

    filtros_ids.each do |clave|
      valor = params[clave]
      next if valor.nil?

      unless valor.is_a?(Array) && valor.all? { |v|
        v.nil? || v == '' || id_estadistica_valido?(v)
      }
        return head :bad_request
      end
    end

    if params[:estatus]
      permitidos = Especie::ESTATUS.map { |e| e.first.to_s }

      unless params[:estatus].is_a?(Array) &&
             params[:estatus].all? { |v|
               permitidos.include?(v.to_s)
             }
        return head :bad_request
      end
    end

    %i[id id_gi solo_categoria].each do |clave|
      valor = params[clave]
      next if valor.nil? || valor == ''

      return head :bad_request unless id_estadistica_valido?(valor)
    end

    pagina = params[:pagina]

    unless pagina.nil?
      return head :bad_request unless
        id_estadistica_valido?(pagina) &&
        pagina.to_i <= 10_000
    end

    por_pagina = params[:por_pagina]

    unless por_pagina.nil?
      return head :bad_request unless
        id_estadistica_valido?(por_pagina) &&
        Busqueda::POR_PAGINA.include?(por_pagina.to_i)
    end

    if params[:nombre] &&
       (!params[:nombre].is_a?(String) || params[:nombre].length > 255)
      return head :bad_request
    end

    tipo = params[:tipoResultado]

    unless tipo.nil? || tipo == '' ||
           %w[mayorCero cero mayorIgualCero].include?(tipo)
      return head :bad_request
    end

    nivel = params[:nivel]

    unless nivel.nil? || nivel == '' ||
           %w[>= > = <= <].include?(nivel)
      return head :bad_request
    end

    if params[:cat] && !params[:cat].is_a?(String)
      return head :bad_request
    end
  end

  def id_estadistica_valido?(valor)
    return false unless valor.is_a?(String) || valor.is_a?(Integer)
    return false unless valor.to_s.match?(/\A[0-9]+\z/)

    valor.to_i.between?(1, 2_147_483_647)
  end

  private :valida_parametros_estadisticas, :id_estadistica_valido?


end
