class BusquedasRegionesController < ApplicationController

  before_action :valida_parametros_regionales
	
	skip_before_action :set_locale

  protect_from_forgery with: :exception, prepend: true

  rescue_from ActionController::InvalidAuthenticityToken,
              with: :token_csrf_invalido

  before_action :valida_metodo_regional, only: :especies
	layout false, only: [:especies, :ejemplares]
	
	# Registros con un radio alreadedor de tu ubicación
	def ubicacion
	end
	
	# /explora-por-region
	def por_region
		@no_render_busqueda_basica = true
		cache_filtros_ev
	end

	# Servicio para consultar las especies por region, contempla filtros y cache
	def especies
		br = BusquedaRegion.new
		br.params = params
		
		respond_to do |format|
			format.html do
				br_guia = BusquedaRegion.new
				br_guia.params = params
				br_guia.valida_descarga_guia
				
				cache_filtros_ev
				br.especies
				@resp = br.resp
				
				if br_guia.resp[:estatus] && br.totales.between?(1, BusquedaRegion::MAX_ESPECIES_GUIA)
					@valida_guia = true
				else
					@valida_guia = false
				end
			end
			format.xlsx do
				br.original_url = url_descarga_regional
				br.descarga_taxa_excel
				render json: br.resp
			end
			format.json do
				if params[:guia] == "1"
					
					br.original_url = url_descarga_regional
					br.valida_descarga_guia
					
					if br.resp[:estatus]
						br.descarga_taxa_pdf
					end
					
					render json: br.resp and return
				else
					br.especies
					render json: br.resp and return
				end
			end
			
			format.pdf do
				br = BusquedaRegion.new
				br.params = params
				
				if params[:job].present? && params[:job] == "1"
					br.original_url = url_descarga_regional
					br.valida_descarga_guia
					
					if br.resp[:estatus]
						br.descarga_taxa_pdf
					end
					
					render json: br.resp and return
				
				else
                                        render json: {
                                                estatus: false,
                                                msg: 'La generación directa de guías ya no está disponible'
                                        }, status: :gone, content_type: 'application/json' and return
				end
			end
		
		end
	end

	def guia
		render 'busquedas_regiones/guias/especies'
	end
	
	# Regresa todos los registros de la especie seleccionada
	def ejemplares
		snib = Geoportal::Snib.new
		snib.params = params
		snib.ejemplares
		
		render json: snib.resp
	end
	
	# Regresa la información asociada a un ejemplar por medio de su ID
	def ejemplar
		snib = Geoportal::Snib.new
		snib.params = params
		snib.ejemplar
		
		render json: snib.resp
	end
	
	# Devuelve los municipios por el estado seleccionado
	def municipios_por_estado
		resp = {}
		resp[:estatus] = false
		
		if params[:region_id].present?
			resp[:estatus] = true
			parent_id = Estado::CORRESPONDENCIA[params[:region_id].to_i]
			municipios = Municipio.campos_min.where(cve_ent: parent_id)
			resp[:resultados] = municipios.map{|m| {region_id: m.region_id, nombre_region: m.nombre_region}}
			resp[:parent_id] = parent_id
		else
			resp[:msg] = 'El argumento region_id está vacio'
		end
		
		render json: resp
	end


  private

  def token_csrf_invalido
    render json: {
      estatus: false,
      msg: 'La sesion ha expirado o el token de seguridad es invalido. Recarga la pagina.'
    }, status: 422
  end

  def url_descarga_regional
    filtros = params.permit(
      :tipo_region,
      :region_id,
      :especie_id,
      :nombre,
      :pagina,
      :por_pagina,
      grupo: [],
      dist: [],
      edo_cons: [],
      prior: [],
      ambiente: [],
      uso: [],
      forma: []
    ).to_h

    BusquedaRegion.url_publica(filtros)
  end

  def valida_metodo_regional
    descarga = request.format.xlsx? ||
      (request.format.json? && params[:guia] == "1") ||
      (request.format.pdf? && params[:job] == "1")

    if descarga && !request.post?
      response.set_header("Allow", "POST")

      return render json: {
        estatus: false,
        msg: 'La descarga requiere una solicitud POST'
      }, status: :method_not_allowed
    end

    if request.post? && !descarga
      response.set_header("Allow", "GET")

      return render json: {
        estatus: false,
        msg: 'La consulta requiere una solicitud GET'
      }, status: :method_not_allowed
    end
  end

  def valida_parametros_regionales
    tipo = params[:tipo_region]

    unless tipo.nil? || tipo == '' ||
           %w[estado municipio anp ecorregion].include?(tipo)
      return parametro_regional_invalido(:tipo_region)
    end

    region = params[:region_id]

    unless region.nil? || region == ''
      unless id_regional_valido?(region)
        return parametro_regional_invalido(:region_id)
      end

      if tipo.blank?
        return parametro_regional_invalido(:tipo_region)
      end
    end

    especie = params[:especie_id]

    unless especie.nil? || especie == '' ||
           id_regional_valido?(especie)
      return parametro_regional_invalido(:especie_id)
    end

    %i[dist edo_cons prior ambiente].each do |clave|
      valores = params[clave]
      next if valores.nil?

      unless valores.is_a?(Array) &&
             valores.all? { |v|
               v.nil? || v == '' || id_regional_valido?(v)
             }
        return parametro_regional_invalido(clave)
      end
    end

    %i[uso forma].each do |clave|
      valores = params[clave]
      next if valores.nil?

      unless valores.is_a?(Array) &&
             valores.all? { |v|
               v.is_a?(String) &&
               v.match?(/\A[0-9]+(?:-[0-9]+){0,6}\z/)
             }
        return parametro_regional_invalido(clave)
      end
    end

    nombre = params[:nombre]

    unless nombre.nil? ||
           (nombre.is_a?(String) && nombre.length <= 255)
      return parametro_regional_invalido(:nombre)
    end

    pagina = params[:pagina]

    unless pagina.nil? ||
           (id_regional_valido?(pagina) &&
            pagina.to_i <= 10_000)
      return parametro_regional_invalido(:pagina)
    end

    limite = params[:por_pagina]

    permitidos = [
      BusquedaRegion::ESPECIES_POR_PAGINA,
      *BusquedaRegion::ESPECIES_POR_PAGINA_API
    ]

    unless limite.nil? ||
           (id_regional_valido?(limite) &&
            permitidos.include?(limite.to_i))
      return parametro_regional_invalido(:por_pagina)
    end
  end

  def id_regional_valido?(valor)
    return false unless valor.is_a?(String) ||
                        valor.is_a?(Integer)

    return false unless valor.to_s.match?(/\A[0-9]{1,10}\z/)

    valor.to_i.between?(1, 2_147_483_647)
  end

  def parametro_regional_invalido(clave)
    render json: {
      estatus: false,
      msg: "Parametro invalido: #{clave}"
    }, status: :bad_request
  end

end
