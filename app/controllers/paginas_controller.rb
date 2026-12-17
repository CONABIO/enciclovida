# Controlador de contenido por paginas
class PaginasController < ApplicationController
  skip_before_action :set_locale
  layout 'application'

  def polinizadores
    tipo = params[:tipo_polinizador] || 'todos_interaccion'
    clase = params[:clase_polinizador]
    pagina = (params[:pagina] || 1).to_i
    por_pagina = (params[:por_pagina] || 20).to_i

    @taxones = TransformaNombre.buscar_polinizadores_por_tipo(tipo, pagina, por_pagina, clase)
    @totales = TransformaNombre.contar_polinizadores_por_tipo(tipo, clase)
    @por_categoria = []

    response.headers['x-total-entries'] = @totales.to_s if @totales > 0

    if request.xhr?
      render partial: 'paginas/resultados_polinizadores', layout: false
    else
      render 'paginas/polinizadores'
    end
  end
end
