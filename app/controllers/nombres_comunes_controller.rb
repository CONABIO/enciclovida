class NombresComunesController < ApplicationController
  LIMITE_DEFAULT = 100
  LIMITE_MAXIMO = 200
  OFFSET_MAXIMO = 100_000
  ID_MAXIMO = 2_147_483_647

  before_action :set_nombr_comune, only: :show

  def index
    limite = entero_en_rango(
      params[:limit],
      minimo: 1,
      maximo: LIMITE_MAXIMO,
      defecto: LIMITE_DEFAULT
    )

    offset = entero_en_rango(
      params[:offset],
      minimo: 0,
      maximo: OFFSET_MAXIMO,
      defecto: 0
    )

    if limite.nil? || offset.nil?
      return responde_error(
        "Parametros de paginacion invalidos",
        :bad_request
      )
    end

    @nombres_comunes = NombreComun
      .order(id: :asc)
      .limit(limite)
      .offset(offset)

    if request.format.json?
      @nombres_comunes = @nombres_comunes.to_a

      ActiveRecord::Associations::Preloader.new(
        records: @nombres_comunes,
        associations: :especies,
        scope: Especie.order(nombre_cientifico: :asc)
      ).call

      especies = @nombres_comunes.flat_map do |nombre_comun|
        nombre_comun.especies.to_a
      end

      ActiveRecord::Associations::Preloader.new(
        records: especies,
        associations: :categoria_taxonomica
      ).call
    end
  end

  def show
  end

  def buscar
    @q = params[:q].to_s
    @nombresComunes = ''

    if @q.present?
      @nombresComunes = NombreComun
        .where("NomComun COLLATE utf8_unicode_ci LIKE ?", "%#{NombreComun.sanitize_sql_like(@q)}%")
        .order(:nombre_comun)
        .limit(1)
        .pluck(:nombre_comun)
        .first.to_s
    end

    respond_to do |format|
      format.html
      format.json { render json: @nombresComunes.to_json }
    end
  end


  private

  def set_nombr_comune
    id = entero_en_rango(
      params[:id],
      minimo: 1,
      maximo: ID_MAXIMO
    )

    if id.nil?
      return responde_error(
        "Identificador invalido",
        :bad_request
      )
    end

    @nombr_comune = NombreComun.find_by(id: id)

    unless @nombr_comune
      responde_error(
        "Nombre comun no encontrado",
        :not_found
      )
    end
  end

  def entero_en_rango(valor, minimo:, maximo:, defecto: nil)
    return defecto if valor.nil?
    return nil unless valor.is_a?(String) || valor.is_a?(Integer)

    cadena = valor.to_s

    return nil unless cadena.match?(/\A[0-9]{1,10}\z/)

    numero = cadena.to_i

    numero.between?(minimo, maximo) ? numero : nil
  end

  def responde_error(mensaje, estado)
    if request.format.json?
      render json: { error: mensaje }, status: estado
    else
      head estado
    end
  end
end
