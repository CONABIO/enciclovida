class BusquedasController < ApplicationController

  before_action only: :resultados, if: -> {params[:busqueda] == 'avanzada'} do
    @no_render_busqueda_basica = true
  end

  before_action only: [:avanzada, :por_clasificacion, :por_clasificacion_hojas] do
    @no_render_busqueda_basica = true
  end

  before_action :set_especie, only: [:por_clasificacion, :por_clasificacion_hojas]
  skip_before_action :set_locale, only: [:cat_tax_asociadas]
  layout false, only: [:por_clasificacion_hojas]

  # REVISADO: Los filtros de la busqueda avanzada
  def avanzada
    cache_filtros_ev
  end

  # REVISADO: Los resultados de busqueda basica o avanzada
  def resultados
    # Por si no coincidio nada
    @taxones = Especie.none

    if params[:busqueda] == 'basica'
      resultados_basica
    elsif params[:busqueda] == 'avanzada'
      resultados_avanzada
    else  # Default, error
      respond_to do |format|
        format.html { redirect_to  '/inicio/error', :notice => 'Búsqueda incorrecta por favor inténtalo de nuevo.' }
        format.json { render json: {taxa: []} }
      end
    end  # Fin if busqueda
  end

  # Compatibilidad con la antigua ruta de checklist
  def checklist
    unless [:html, :pdf, :xlsx].include?(request.format.symbol)
      return head :not_acceptable
    end

    filtros = params.permit(
      :id, :id_gi, :nombre, :cat, :nivel,
      dist: [], edo_cons: [], prior: [],
      ambiente: [], reg: [], uso: [],
      forma: [], estatus: [], f_desc: []
    ).to_h

    filtros_busqueda = filtros.except(
      'cat', 'nivel', 'f_desc'
    )

    unless filtros_busqueda.values.any?(&:present?)
      return head :bad_request
    end

    redirect_to busquedas_resultados_path(
      filtros.merge(
        busqueda: 'avanzada',
        checklist: '1',
        format: request.format.symbol
      )
    )
  end

  def dame_listas
    respond_to do |format|
      format.html { render :json => dameListas(@listas) }
    end
  end

  # REVISADO: Las categoras asociadas de acuerdo al taxon que escogio
  def cat_tax_asociadas
    especie = Especie.find(params[:id])
    @categorias = especie.cat_tax_asociadas
    render layout: false
  end

  def tabs
  end

  # Duvuelve la clasificacion taxonomica en forma de arbol
  def por_clasificacion
    if I18n.locale.to_s == 'es-cientifico'
      if @especie
        @taxones = Especie.arbol_inicial(@especie, 3)
      else
        @reinos = true
        @taxones = Especie.arbol_reinos(3)
      end

    else  # Vista general
      if @especie
        @taxones = Especie.arbol_inicial_obligatorias(@especie, 22)
        consulta_redis
      else
        @reinos = true
        @taxones = Especie.arbol_reinos(22)
      end
    end

    if params['fromShow']
      # Se debe especificar el nombre del archivo completo ya q al ser una llamada ajax, pide el JS por default
      render 'busquedas/clasificacion/por_clasificacion.erb', :layout => false, :locals => {conBuscador: false}
    else
      respond_to do |format|
        format.html { render 'busquedas/clasificacion/por_clasificacion', :locals => {conBuscador: true} }
        format.json { render 'busquedas/clasificacion/por_clasificacion.js.erb' }
      end
    end

  end

  # Devuelve las hojas de la categoria taxonomica con el nivel siguiente en cuestion
  def por_clasificacion_hojas
    if I18n.locale.to_s == 'es-cientifico'
      if @especie
        @taxones = Especie.arbol_hojas(@especie, 3, 'id_nombre_ascendente')
      end

    else  # Vista general
      if @especie
        @taxones = Especie.arbol_hojas_obligatorias(@especie, 22, 'id_ascend_obligatorio')
        consulta_redis
      end
    end

    render 'busquedas/clasificacion/por_clasificacion_hojas'
  end

  

  private

  # Consulta el redis para desplegar los datos
  def consulta_redis
    matcher = Soulmate::Matcher.new('especie')

    @taxones.each do |taxon|
      next unless taxon.nivel1 == 7 && taxon.nivel3 == 0

      begin
        resultados = matcher.matches_for_term(
          taxon.nombre_cientifico,
          limit: 5
        )

        coincidencia = resultados.find do |especie|
          especie.dig('data', 'id') == taxon.id
        end

        taxon.jres = coincidencia['data'] if coincidencia
      rescue StandardError => e
        Rails.logger.warn(
          "Error consultando Soulmate para taxon #{taxon.id}: #{e.class}"
        )
      end
    end
  end


  # TODO: falta ver el funcionamiento del checklist; ¿talves contempalr la tabla plana?
  def resultados_basica
    pagina = (params[:pagina] || 1).to_i

    busqueda = BusquedaBasica.new
    busqueda.params = params
    busqueda.es_cientifico = I18n.locale.to_s == 'es-cientifico' ? true : false
    busqueda.original_url = request.original_url
    busqueda.formato = request.format.symbol.to_s
    busqueda.resultados_basica

    @totales = busqueda.totales
    @por_categoria = busqueda.por_categoria || []
    @taxones = busqueda.taxones
    @fuzzy_match = busqueda.fuzzy_match

    response.headers['x-total-entries'] = @totales.to_s if @taxones.present?

    respond_to do |format|

      if params[:solo_categoria].present? && @taxones.length > 0 && pagina == 1  # Imprime el inicio de un TAB
        format.html { render :partial => 'busquedas/resultados' }
        format.json { render json: {taxa: @taxones} }
        format.xlsx { descargar_taxa_excel }
      elsif pagina > 1 && @taxones.length > 0  # Imprime un set de resultados con el scrolling
        # Despliega el paginado del TAB que tiene todos
        format.html { render :partial => 'busquedas/_resultados' }
        format.json { render json: {taxa: @taxones} }
      elsif (@taxones.length == 0 || @totales == 0) && pagina > 1  # Cuando no hay resultados en la busqueda o el scrolling
        format.html { render plain: '' }
        format.json { render json: {taxa: []} }
      else  # Ojo si no entro a ningun condicional desplegará el render normal (resultados.html.erb)
        format.html { render action: 'resultados' }
        format.json { render json: { taxa: @taxones, x_total_entries: @totales, por_categoria: @por_categoria.present? ? @por_categoria : [] } }
        format.xlsx { descargar_taxa_excel }
      end
    end  # end respond_to
  end

  # TODO: falta ver el funcionamiento del checklist; ¿talves contempalr la tabla plana?
  def resultados_avanzada
    pagina = (params[:pagina] || 1).to_i

    busqueda = BusquedaAvanzada.new
    busqueda.params = params
    busqueda.es_cientifico = I18n.locale.to_s == 'es-cientifico' ? true : false
    busqueda.original_url = request.original_url
    busqueda.formato = request.format.symbol.to_s
    busqueda.resultados_avanzada

    @totales = busqueda.totales
    @por_categoria = busqueda.por_categoria || []
    @taxones = busqueda.taxones

    response.headers['x-total-entries'] = @totales.to_s if @totales > 0

    respond_to do |format|
      if params[:solo_categoria].present? && @taxones.length > 0 && pagina == 1  # Imprime el inicio de un TAB
        format.html { render :partial => 'busquedas/resultados' }
        format.json { render json: {taxa: @taxones} }
        format.xlsx { descargar_taxa_excel }
      elsif pagina > 1 && @taxones.length > 0  # Imprime un set de resultados con el scrolling
        format.html { render :partial => 'busquedas/_resultados' }
        format.json { render json: {taxa: @taxones} }
      elsif (@taxones.length == 0 || @totales == 0) && pagina > 1  # Cuando no hay resultados en la busqueda o el scrolling
        format.html { render plain: '' }
        format.json { render json: {taxa: []} }
      elsif params[:checklist].present? && params[:checklist].to_i == 1  # Imprime el checklist de la taxa dada
        @bibliografias = []
        @categorias_checklist = busqueda.categorias_checklist

        format.html { render 'busquedas/checklist/checklists' }
        format.pdf do  #Para imprimir el listado en PDF
          #ruta = Rails.root.join('public', 'pdfs').to_s
          #fecha = Time.now.strftime("%Y%m%d%H%M%S")
          #pdf = "#{ruta}/#{fecha}_#{rand(1000)}.pdf"
          #FileUtils.mkpath(ruta, :mode => 0755) unless File.exist?(ruta)

          render pdf: 'listado_de_especies',
                 template: 'busquedas/checklist/checklists',
                 formats: [:pdf],
                 layout: false,
                 enable_local_file_access: true,
                 disable_javascript: true,
                 quiet: true,
                 raise_on_all_errors: true,
                 encoding: 'UTF-8',
                 page_size: 'Letter',
                 disposition: 'attachment',
                 #show_as_html: true,
                 header: {
                     html: {
                         template: 'busquedas/checklist/header',
                         formats: [:html],
                         layout: false
                     },
                     line: true,
                     spacing: 5,
                 },
                 footer: {
                     html: {
                         template: 'busquedas/checklist/footer',
                         formats: [:html],
                         layout: false
                     },
                     right: '[page] de [topage]',
                     line: true,
                     spacing: 3
                 },
                 margin: {
                     top: 23,
                     bottom: 20
                 }
        end
        format.xlsx do
          render json: {
            estatus: false,
            msg: 'La exportacion Excel del checklist aun no esta disponible'
          }, status: :not_implemented, content_type: 'application/json'
        end
      else  # Ojo si no entro a ningun condicional desplegará el render normal (resultados.html.erb)
        cache_filtros_ev
        #set_filtros

        format.html { render action: 'resultados' }
        format.json { render json: { taxa: @taxones, x_total_entries: @totales, por_categoria: @por_categoria, por_categroria: @por_categoria } }
        format.xlsx { descargar_taxa_excel }
      end

    end  # end respond_to
  end

  # REVISADO: La descarga de taxa en busqueda basica o avanzada
  def descargar_taxa_excel
    columnas = Array(params[:f_desc]).reject(&:blank?).join(',')
    correo = params[:correo].to_s.strip

    if columnas.blank? || @totales.to_i <= 0
      return render json: { estatus: 0 }
    end

    unless Usuario::CORREO_REGEX.match?(correo)
      return render json: { estatus: 0 }
    end

    lista = Lista.new(
      columnas: columnas,
      formato: 'xlsx',
      cadena_especies: request.original_url,
      usuario_id: 0,
      nombre_lista: "#{Time.now.strftime('%Y-%m-%d_%H-%M-%S-%L')}_taxa_EncicloVida|#{correo}"
    )

    @atributos = columnas

    unless lista.save
      Rails.logger.error("Error al guardar lista: #{lista.errors.full_messages.join(', ')}")
      return render json: { estatus: 0 }
    end

    opciones = {
      busqueda: @taxones.to_sql,
      es_busqueda: true,
      correo: correo,
      original_url: request.original_url.gsub('.xlsx?', '?')
    }

    if Rails.env.production?
      job = ExportarListaJob.perform_later(lista.id, 'xlsx', opciones)
      exito = job.present? && job.successfully_enqueued?
    else
      resultado = lista.to_excel(opciones)
      exito = resultado.is_a?(Hash) && resultado[:estatus] == true
    end

    render json: { estatus: exito ? 1 : 0 }

  rescue ActiveJob::EnqueueError, SolidQueue::Job::EnqueueError => e
    Rails.logger.error("Error al encolar exportacion Excel: #{e.class}: #{e.message}")
    render json: { estatus: 0 }
  end

  # REVISADO: Parametros para poner en los filtros y saber cual escogio
  def set_filtros
    @setParams = {}

    params.each do |k,v|
      # Evitamos valores vacios
      next unless v.present?

      case k
      when 'id', 'nombre', 'por_pagina'
        @setParams[k] = v
      when 'edo_cons', 'dist', 'prior', 'estatus', 'uso', 'ambiente', 'reg'
        if @setParams[k].present?
          @setParams[k] << v.map{ |x| x.parameterize if x.present?}
        else
          @setParams[k] = v.map{ |x| x.parameterize if x.present?}
        end
      else
        next
      end
    end
  end

  def set_especie
    if params[:especie_id].present?
      begin
        @especie = Especie.find(params[:especie_id])
      rescue
        render 'shared_b4/error' and return
      end
    end
  end

end
