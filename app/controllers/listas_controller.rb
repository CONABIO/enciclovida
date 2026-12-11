class ListasController < ApplicationController
  # Para crear listas de taxones o para exportar los datos y mandarlos al correo, y tambien valida el excel de estatales

  skip_before_action :set_locale, only: [:aniade_taxones_seleccionados, :dame_listas, :create, :update, :destroy]
  protect_from_forgery with: :exception, prepend: true

  rescue_from ActionController::InvalidAuthenticityToken,
              with: :token_csrf_invalido

  before_action :authenticate_usuario!
  before_action :set_lista, only: [:show, :edit, :update, :destroy]

  layout :layout_listas

  private def layout_listas
    return false if %w[dame_listas aniade_taxones_seleccionados].include?(action_name)

    'application'
  end

  # GET /listas
  # GET /listas.json
  def index
    @listas = listas_personales.limit(50).to_a

    ids_por_lista = @listas.to_h do |lista|
      ids = lista.cadena_especies.to_s.split(',')
                 .first(6)
                 .map(&:strip)
                 .select { |id| id.match?(/\A[0-9]{1,10}\z/) }
                 .map(&:to_i)
                 .select { |id| id.between?(1, 2_147_483_647) }

      [lista.id, ids]
    end

    nombres = Especie.where(id: ids_por_lista.values.flatten.uniq)
                     .pluck(:id, :nombre_cientifico)
                     .to_h

    @taxones_por_lista = ids_por_lista.transform_values do |ids|
      ids.filter_map { |id| nombres[id] }.join(', ')
    end
  end

  # GET /listas/1
  # GET /listas/1.json
  def show
    respond_to do |format|
      format.html
      format.json
      format.csv do
        if @lista.columnas_incompatibles.any?
          render plain: 'Actualiza las columnas de la lista antes de descargarla.',
                 content_type: 'text/plain',
                 status: 422
        else
          send_data @lista.to_csv,
                    filename: "#{@lista.nombre_lista}.csv",
                    type: 'text/csv; charset=utf-8',
                    disposition: 'attachment'
        end
      end
      #format.xls # { send_data @products.to_csv(col_sep: "\t") }
    end
  end

  # GET /listas/new
  def new
    @lista = Lista.new
  end

  # GET /listas/1/edit
  def edit
  end

  # POST /listas
  # POST /listas.json
  def create
    @lista = Lista.new(lista_params)
    @lista.usuario_id = current_usuario.id
    columnas = columnas_personales
    return head :bad_request unless columnas

    @lista.columnas = columnas.join(',')

    respond_to do |format|
      if @lista.save
        format.html { redirect_to lista_path(@lista), notice: 'La lista fue creada satisfactoriamente.' }
        format.json { render action: 'show', status: :created, location: lista_url(@lista) }
      else
        format.html { render action: 'new' }
        format.json { render json: @lista.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /listas/1
  # PATCH/PUT /listas/1.json
  def update
    columnas = columnas_personales
    return head :bad_request unless columnas

    @lista.columnas = columnas.join(',')

    respond_to do |format|
      if @lista.update(lista_params)
        format.html { redirect_to lista_path(@lista), notice: 'La lista fue actualizada satisfactoriamente.' }
        format.json { head :no_content }
      else
        format.html { render action: 'edit' }
        format.json { render json: @lista.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /listas/1
  # DELETE /listas/1.json
  def destroy
    return head :unprocessable_entity unless @lista.destroy

    respond_to do |format|
      format.html { redirect_to listas_url, status: :see_other }
      format.json { head :no_content }
    end
  end

  # Consumido con ajax
  def dame_listas
    if usuario_signed_in?
      @listas = listas_personales.limit(10)
    else
      render plain: 'Para poder ver tus listas necesitas iniciar sesión'
    end
  end

  # Aniade los taxones seleccionados con las cajas
  def aniade_taxones_seleccionados
    listas_ids = normaliza_ids_personales(
      params[:listas], limite: 50
    )

    especies_ids = normaliza_ids_personales(
      params[:especies], limite: 1000
    )

    return head :bad_request unless listas_ids && especies_ids

    existentes = Especie.where(id: especies_ids).pluck(:id)

    return head :unprocessable_entity unless
      (especies_ids - existentes).empty?

    Lista.transaction(requires_new: true) do
      listas = listas_personales.where(id: listas_ids)
                               .order(:id)
                               .lock
                               .to_a

      unless listas.size == listas_ids.size
        raise ActiveRecord::RecordNotFound
      end

      listas.each do |lista|
        anteriores = lista.cadena_especies.to_s.split(',')
        nuevos = especies_ids.map(&:to_s)

        cadena = (anteriores + nuevos).uniq.join(',')

        if cadena.bytesize > 65_535
          raise ArgumentError, 'La lista excede su capacidad'
        end

        lista.update!(cadena_especies: cadena)
      end
    end

    redirect_back fallback_location: listas_path,
                  allow_other_host: false,
                  notice: 'Taxones incluidos correctamente.',
                  status: :see_other

  rescue ActiveRecord::RecordNotFound
    head :not_found
  rescue ActiveRecord::RecordInvalid, ArgumentError
    head :unprocessable_entity
  end

  # Aniade todos los taxones que salieron en el query
  def aniade_taxones_query
  end

  # Envia por correo los taxones seleccionados con las cajas
  def envia_taxones_seleccionados
  end

  # Envia por correo los taxones que saieron con el query
  def envia_taxones_query
  end


  private

  # Use callbacks to share common setup or constraints between actions.
  def token_csrf_invalido
    render plain: 'Token de seguridad invalido',
           status: 422
  end

  def listas_personales
    Lista.where(usuario_id: current_usuario.id)
         .where.not(usuario_id: 0)
  end

  def set_lista
    id = params[:id]

    unless id.is_a?(String) &&
           id.match?(/\A[0-9]{1,10}\z/) &&
           id.to_i.between?(1, 2_147_483_647)
      return head :not_found
    end

    @lista = listas_personales.find_by(id: id.to_i)

    head :not_found unless @lista
  end

  # Never trust parameters from the scary internet, only allow the white list through.
  def normaliza_ids_personales(valores, limite:)
    return unless valores.is_a?(Array)
    return if valores.empty? || valores.size > limite

    ids = []

    valores.each do |valor|
      return unless valor.is_a?(String) || valor.is_a?(Integer)

      texto = valor.to_s

      return unless texto.match?(/\A[0-9]{1,10}\z/)

      id = texto.to_i

      return unless id.between?(1, 2_147_483_647)

      ids << id
    end

    ids.uniq
  end

  def columnas_personales
    columnas = params[:columnas]

    return unless columnas.is_a?(Array)
    return if columnas.empty? || columnas.size > 200

    return unless columnas.all? do |columna|
      columna.is_a?(String) && columna.bytesize <= 100
    end

    permitidas = Lista.columnas_permitidas

    return unless (columnas - permitidas).empty?

    columnas.uniq
  end

  def lista_params
    datos = params.require(:lista)

    unless datos.is_a?(ActionController::Parameters) &&
           datos[:nombre_lista].is_a?(String)
      raise ActionController::BadRequest, 'Nombre de lista invalido'
    end

    datos.permit(:nombre_lista)
  end
end
