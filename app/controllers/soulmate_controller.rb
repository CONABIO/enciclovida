class SoulmateController < ApplicationController
  include Soulmate::Helpers

  TIPOS_PERMITIDOS = %w[
    anp estado municipio peces
    clase cohorte division epifamilia especie
    estirpe familia forma genero grado grupo
    grupo_especies infraclase infraorden
    infraphylum infrareino orden parvorden
    phylum raza reino seccion serie subclase
    subcohorte subdivision subespecie subfamilia
    subforma subgenero suborden subphylum
    subreino subseccion subserie subterclase subtribu
    subvariedad superclase supercohorte
    superdivision superfamilia superorden
    superphylum supertribu suprafamilia
    tribu variedad
  ].freeze

  def index
    render json: {
      soulmate: Soulmate::Version::STRING,
      status: "ok"
    }
  end

  def search
    term = params[:term]
    types = params[:types]

    unless term.is_a?(String) &&
           types.is_a?(Array) &&
           types.all? { |type| type.is_a?(String) }
      return render json: { error: "not found" },
                    status: :not_found
    end

    limit = Integer(params[:limit] || 5, exception: false)

    unless limit && limit.between?(1, 100)
      return render json: { error: "invalid limit" },
                    status: :bad_request
    end

    if term.bytesize > 512 || types.size > 50
      return render json: { error: "invalid search" },
                    status: :bad_request
    end

    tipos = types.map { |type| normalize(type) }.uniq

    unless tipos.all? { |tipo| TIPOS_PERMITIDOS.include?(tipo) }
      return render json: { error: "invalid type" },
                    status: :bad_request
    end

    results = {}

    tipos.each do |normalized_type|

      matcher = Soulmate::Matcher.new(normalized_type)

      results[normalized_type] = matcher.matches_for_term(
        term,
        limit: limit
      )
    end

    render json: {
      term: term,
      results: results
    }
  end
end
