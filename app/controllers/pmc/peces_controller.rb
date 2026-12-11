require 'open-uri'

class Pmc::PecesController < Pmc::PmcController

  before_action do
    @no_render_busqueda_basica = true
  end

  before_action :set_pez, only: [:show, :edit, :update, :destroy]
  before_action :authenticate_usuario!, :except => [:show, :busqueda, :dameNombre, :index]
  before_action :only => [:new, :update, :edit, :create, :destroy] do
    tiene_permiso?('AdminPeces', true)  # Minimo administrador... de peces duh!
  end

  def index
    url = 'https://www.biodiversidad.gob.mx/diversidad/alimentos/peces/'
    html = URI.open(url, open_timeout: 5, read_timeout: 10 )
    @doc = Nokogiri::HTML(html).css('#introenciclovida, #introenciclovida2')
    @doc.xpath('//comment()').remove
    @doc.each do |el|
      el.traverse do |n|
        next unless n.matches?('img')
        src = n['src']
        next if src.blank?
        unless src.include?('biodiversidad.gob.mx')
          n['src'] = URI.join('https://www.biodiversidad.gob.mx/', src).to_s
        end
        n['class'] = [n['class'], 'img-fluid'].compact.join(' ')
      end
    end
    @doc.css('map[name="enciclovida"] area').each do |area|
      if %w[
        http://enciclovida.mx/pmc/peces/busqueda
        https://enciclovida.mx/pmc/peces/busqueda
      ].include?(area['href'])
        area['href'] = busqueda_pmc_pez_index_path
        area['alt'] = 'Consultar el semáforo de consumo responsable'
        area['target'] = '_blank'
        area['rel'] = 'noopener noreferrer'
      end
    end

    destinos_permitidos = %w[
      #collapseOne
      #collapseTwo
      #collapseThree
      #collapseFour
      #collapseFive
      #collapseSix
      #collapseSeven
    ]

    @doc.css('[data-toggle], [data-target]').each do |elemento|
      permitido = elemento.name == 'button' &&
                   elemento['data-toggle'] == 'collapse' &&
                   destinos_permitidos.include?(elemento['data-target'])

      unless permitido
        elemento.remove_attribute('data-toggle')
        elemento.remove_attribute('data-target')
      end
    end

    @doc.css('button').each do |boton|
      boton['type'] = 'button'
    end

    @doc.css('a[target="_blank"], area[target="_blank"]').each do |enlace|
      enlace['rel'] = 'noopener noreferrer'
    end

    @doc = @doc.to_html
  end

  # Busqueda por pez y marisco
  before_action :valida_parametros_busqueda, only: :busqueda

  def busqueda
    @filtros = Pmc::Criterio.dame_filtros
    @grupos = Especie.select_grupos_iconicos.where(nombre_cientifico: Pmc::Pez::GRUPOS_PECES_MARISCOS)
    @peces = Pmc::Pez.filtros_peces

    especies = Especie.arel_table
    adicionales = Adicional.arel_table
    catalogos = EspecieCatalogo.arel_table

    if params[:id].present?  # Busqueda cuando selecciono un nombre en redis
      @peces = @peces.where(especie_id: params[:id])
    elsif params[:nombre].present? # Busqueda por nombre científico o comunes
      patron = "%#{Especie.sanitize_sql_like(params[:nombre].downcase, '!')}%"

      nombre_comun = Arel::Nodes::NamedFunction.new(
        'LOWER', [adicionales[:nombres_comunes]]
      )

      nombre_cientifico = Arel::Nodes::NamedFunction.new(
        'LOWER',
        [especies[Especie.attribute_alias(:nombre_cientifico)]]
      )

      comun = nombre_comun.matches(patron, '!')
      cientifico = nombre_cientifico.matches(patron, '!')

      @peces = @peces.where(comun.or(cientifico))
    end

    # Busqueda con pesquerias
    @peces = @peces.where(especie_id: params[:pesquerias]) if params[:pesquerias].present?

    # Filtros globales
    @peces = @peces.where("peces_propiedades.propiedad_id = ?", params[:grupos]) if params[:grupos].present?
    @peces = @peces.where("criterios.id IN (?)", params[:tipo_capturas]) if params[:tipo_capturas].present?
    @peces = @peces.where("criterios.id IN (?)", params[:tipo_vedas]) if params[:tipo_vedas].present?
    @peces = @peces.where("criterios.id IN (?)", params[:procedencias]) if params[:procedencias].present?
    if params[:cnp].present?
      ids_cnp = params[:cnp].flat_map do |valor|
        valor.split(',').map(&:to_i)
      end.uniq

      @peces = @peces.where(
        Pmc::Criterio.arel_table[:id].in(ids_cnp)
      )
    end

    # Para tomar las categorias de riesgo de catalogos
    if params[:edo_cons].present?
      columna = catalogos[EspecieCatalogo.attribute_alias(:catalogo_id)]

      @peces = @peces.left_joins(:especies_catalogos)
        .where(columna.in(Array(params[:edo_cons])))
    end

    # Filtro de grupo iconico
    if params[:grupos_iconicos].present? && params[:grupos_iconicos].any?
      ids = params[:grupos_iconicos].map{ |id| ",#{id}," }
      columna = especies[
        Especie.attribute_alias(:ancestry_ascendente_directo)
      ]

      condicion = Arel::Nodes::Regexp.new(
        columna, Arel::Nodes.build_quoted(ids.join('|'))
      )

      @peces = @peces.where(condicion)
    end

    # La asigno aqui para que se encuentre más abajo
    recomendacion = params[:semaforo_recomendacion]

    # Busqueda con estrella
    if (params[:semaforo_recomendacion].present? && params[:semaforo_recomendacion].include?('star')) || params[:commit].blank?
      @peces = @peces.where(con_estrella: 1)
      recomendacion = params[:semaforo_recomendacion]-['star'] if params[:commit].present?  # Quito este valor, para que no busque con expresiones regualres "star"
    end

    # Filtros del SEMAFORO de RECOMENDACIÓN
    if recomendacion.present? && params[:zonas].present?
      regexp = dame_regexp_zonas(zonas: params[:zonas], color_seleccionado: "[#{recomendacion.join('')}]")
      @peces = @peces.where("valor_zonas REGEXP ?", regexp)
    elsif recomendacion.present?
      # Selecciono el valor de sin datos
      if recomendacion.include?('sn')
        rec = "[#{recomendacion.join('')}]{6}"
      else # Cualquier otra combinacion
        rec = recomendacion.map{ |r| r.split('') }.join('|')
      end
      @peces = @peces.where("valor_zonas REGEXP ?", rec)
    elsif params[:zonas].present?
      regexp = dame_regexp_zonas(zonas: params[:zonas])
      @peces = @peces.where("valor_zonas REGEXP ?", regexp)
    end

    respond_to do |format|
      format.html {}
      format.json do
        peces = @peces.to_a

        grupos_conabio = if peces.empty?
          {}
        else
          Pmc::PezPropiedad
            .joins(:propiedad)
            .where(especie_id: peces.map(&:id))
            .where(Pmc::Propiedad.arel_table[:tipo_propiedad].eq('Grupo CONABIO'))
            .order(Pmc::Propiedad.arel_table[:id].asc)
            .pluck(
              Pmc::PezPropiedad.arel_table[:especie_id],
              Pmc::Propiedad.arel_table[:nombre_propiedad]
            )
            .group_by(&:first)
            .transform_values { |filas| filas.first.last }
        end

        @peces_json = peces.map do |t|
          { id: t.id, nombre_comun: t.nombre_comun_principal, nombre_cientifico: t.nombre_cientifico,
            foto: t.imagen, categoria_taxonomica: t.nombre_categoria_taxonomica,
            grupo: grupos_conabio[t.id] }
        end

        render json: @peces_json
      end
    end
  end

  def show
    criterios = @pez.criterio_propiedades.select('*, valor').order(:ancestry)
    @criterios = acomoda_criterios(criterios)
    grupo = @pez.propiedades.where(ancestry: Pmc::Propiedad::GRUPO_ID).first
    @grupo = grupo.present? ? grupo.nombre_propiedad : ''

    respond_to do |format|
      if params[:mini].present?
        @zonas = Pmc::Propiedad.zonas
        render :partial => 'mini_show' and return
      end
      format.html # show.html.erb
      format.json { render json: {pez: @pez, criterios: @criterios}.to_json }
    end
  end

  # GET /peces/new
  def new
    @form_params = { url: '/pmc/peces', method: 'post' }
    @pez = Pmc::Pez.new
  end

  # GET /peces/1/edit
  def edit
    @form_params = {}
  end

  # POST /peces
  def create
    @pez = Pmc::Pez.new(pez_params)

    if @pez.save
      redirect_to pmc_pez_path(@pez), notice: 'El pez fue creado satisfactoriamente.'
    else
      @form_params = { url: '/pmc/peces', method: 'post' }
      render action: 'new'
    end
  end

  # PATCH/PUT /peces/1
  def update
    if @pez.update(pez_params)
      redirect_to @pez, notice: 'El Pez fue actualizado satisfactoriamente.'
    else
      render action: 'edit'
    end
  end

  # DELETE /peces/1
  def destroy
    @pez.destroy
    redirect_to '/pmc/peces', notice: 'El pez fue destruido satisfactoriamente.'
  end

  def dameNombre
    tipo = params[:tipo]
    termino = params[:term]

    unless %w[cientifico comunes].include?(tipo)
      return render json: [{error: 'no encontre'}],
                    status: :bad_request
    end

    valido = termino.is_a?(String) &&
      termino.length <= 255 &&
      !termino.match?(/[[:cntrl:]]/)

    return head :bad_request unless valido

    termino = termino.strip

    return render json: [] if termino.length < 2

    patron = "%#{Especie.sanitize_sql_like(termino, '!')}%"

    case tipo
    when 'cientifico'
      columna = Especie.arel_table[
        Especie.attribute_alias(:nombre_cientifico)
      ]

      consulta = Pmc::Pez.nombres_cientificos_peces
    when 'comunes'
      columna = Adicional.arel_table[:nombres_comunes]

      consulta = Pmc::Pez.nombres_comunes_peces
    end

    resultados = consulta.where(columna.matches(patron, '!'))
      .order(columna.asc, Pmc::Pez.arel_table[:especie_id].asc)
      .limit(50)

    render json: resultados.as_json(only: [:especie_id, :label])
  end


  private

  def id_filtro_valido?(valor)
    (valor.is_a?(String) || valor.is_a?(Integer)) &&
      valor.to_s.match?(/\A[0-9]{1,10}\z/) &&
      valor.to_i.between?(1, 2_147_483_647)
  end

  def valida_parametros_busqueda
    [:id, :grupos].each do |clave|
      valor = params[clave]

      next if valor.nil? || valor == ''

      return head :bad_request unless id_filtro_valido?(valor)
    end

    filtros = [
      :pesquerias, :tipo_capturas, :tipo_vedas,
      :procedencias, :edo_cons, :grupos_iconicos
    ]

    filtros.each do |clave|
      valores = params[clave]

      next if valores.nil?

      valido = valores.is_a?(Array) &&
        valores.size <= 200 &&
        valores.all? { |valor| id_filtro_valido?(valor) }

      return head :bad_request unless valido
    end

    cnp = params[:cnp]

    unless cnp.nil?
      permitidos = Pmc::Criterio.dame_filtros[:cnp].map do |_, valor|
        valor.to_s
      end

      valido = cnp.is_a?(Array) &&
        cnp.size <= permitidos.size &&
        cnp.all? do |valor|
          valor.is_a?(String) && permitidos.include?(valor)
        end

      return head :bad_request unless valido
    end

    nombre = params[:nombre]

    unless nombre.nil?
      valido = nombre.is_a?(String) &&
        nombre.length <= 255 &&
        !nombre.match?(/[[:cntrl:]]/)

      return head :bad_request unless valido
    end

    zonas = params[:zonas]

    unless zonas.nil?
      valido = zonas.is_a?(Array) &&
        zonas.size <= 6 &&
        zonas.all? { |zona| %w[0 1 2 3 4 5].include?(zona) }

      return head :bad_request unless valido
    end

    recomendaciones = params[:semaforo_recomendacion]

    unless recomendaciones.nil?
      valido = recomendaciones.is_a?(Array) &&
        recomendaciones.size <= 5 &&
        recomendaciones.all? do |valor|
          %w[v a r star sn].include?(valor)
        end

      return head :bad_request unless valido
    end

    commit = params[:commit]

    unless commit.nil?
      return head :bad_request unless commit.is_a?(String) &&
        commit.length <= 50
    end
  end

  # Use callbacks to share common setup or constraints between actions.
  def set_pez
    @pez = Pmc::Pez.find(params[:id])
  end

  # Only allow a trusted parameter "white list" through.
  def pez_params
    params.require(:pmc_pez).permit(:especie_id, :veda_fechas, :nombre, peces_criterios_attributes: [:id, :criterio_id, :_destroy],
                                    peces_propiedades_attributes: [:id, :propiedad_id, :_destroy])
  end

  def dame_regexp_zonas(opc = {})
    colores_default = opc[:colores_default] || '[varns]'
    color_seleccionado = opc[:color_seleccionado] || '[var]'
    valor_por_zona = Array.new(6, colores_default)
    opc[:zonas].each do |z|
      valor_por_zona[z.to_i] = color_seleccionado
    end
    valor_por_zona.join('')
  end

  def acomoda_criterios(criterios_obj)
    criterios = {}
    criterios['Grupo'] = []
    criterios['Características'] = []
    criterios['Estado poblacional en el Pacífico'] = []
    criterios['Estado poblacional en el Golfo de México y caribe'] = []
    criterios['suma_caracteristicas'] = 0
    criterios['otros'] = {}

    criterios_obj.each do |c|

      dato = {}
      dato[:nombre] = c.nombre_propiedad
      dato[:valor] = c.valor
      dato[:tipo_propiedad] = c.tipo_propiedad
      dato[:ancestry] = c.ancestry

      case c.ancestry
      when Pmc::Propiedad::NOM_ID.to_s
        nombre_prop = c.nombre_propiedad.estandariza
        criterios['suma_caracteristicas']+= c.valor
        dato[:icono] = "#{nombre_prop}-ev-icon" if nombre_prop != 'no-aplica'
        criterios['Características'][0] = dato
      when Pmc::Propiedad::IUCN_ID.to_s
        nombre_prop = c.nombre_propiedad.estandariza
        criterios['suma_caracteristicas']+= c.valor
        dato[:icono] = "#{nombre_prop}-ev-icon" if nombre_prop != 'no-aplica'
        criterios['Características'][1] = dato
      when Pmc::Propiedad::TIPO_CAPTURA_ID.to_s
        criterios['suma_caracteristicas']+= c.valor
        criterios['Características'][2] = dato
      when Pmc::Propiedad::TIPO_DE_VEDA_ID.to_s
        criterios['suma_caracteristicas']+= c.valor

        if Pmc::Criterio::CON_ADVERTENCIA.include?(c.nombre_propiedad)
          dato[:advertencia] = 'glyphicon glyphicon-exclamation-sign'
        end

        criterios['Características'][3] = dato
      when Pmc::Propiedad::PROCEDENCIA_ID.to_s
        criterios['suma_caracteristicas']+= c.valor

        if Pmc::Criterio::CON_ADVERTENCIA.include?(c.nombre_propiedad)
          dato[:advertencia] = 'glyphicon glyphicon-exclamation-sign'
        end

        criterios['Características'][4] = dato

      when Pmc::Propiedad::ZONAI
        criterios['Estado poblacional en el Pacífico'][0] = dato
      when Pmc::Propiedad::ZONAII
        criterios['Estado poblacional en el Pacífico'][1] = dato
      when Pmc::Propiedad::ZONAIII
        criterios['Estado poblacional en el Pacífico'][2] = dato
      when Pmc::Propiedad::ZONAIV
        criterios['Estado poblacional en el Golfo de México y caribe'][0] = dato
      when Pmc::Propiedad::ZONAV
        criterios['Estado poblacional en el Golfo de México y caribe'][1] = dato
      when Pmc::Propiedad::ZONAVI
        criterios['Estado poblacional en el Golfo de México y caribe'][2] = dato
      else
        if criterios['otros'][c.ancestry[0..6]]
          criterios['otros'][c.ancestry[0..6]] << dato
        else
          criterios['otros'][c.ancestry[0..6]] = [dato]
        end
      end  # End case
    end  # End each criterios

    criterios
  end
end
