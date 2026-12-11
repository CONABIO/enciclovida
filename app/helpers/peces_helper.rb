module PecesHelper

  def checkboxGruposIconicos
    grupos = Array(params[:grupos_iconicos]).map(&:to_s)

    safe_join(@grupos.map do |taxon|
      checkbox = check_box_tag(
        'grupos_iconicos[]',
        taxon.id,
        grupos.include?(taxon.id.to_s),
        id: "grupos_iconicos_#{taxon.id}"
      )

      icono = tag.span(
        title: taxon.nombre_comun_principal,
        class: "btn-title #{taxon.nombre_cientifico.parameterize}-ev-icon"
      )

      tag.label(safe_join([
        checkbox,
        tag.span(icono, class: 'mx-1')
      ]))
    end)
  end

  def checkboxSemaforo
    opciones = {
      v: ['Recomendable', 'semaforo-recomendable'],
      a: ['Poco recomendable', 'semaforo-moderado'],
      r: ['Evita', 'semaforo-evita']
    }

    checkbox_opciones_semaforo(opciones)
  end

  def checkboxSustentable
    opciones = {
      star: ['Pesquerías que hacen esfuerzos para ser sustentables', 'certificacion'],
      sn: ['Especies sin datos', 'semaforo-no-datos']
    }

    checkbox_opciones_semaforo(opciones)
  end

  def checkbox_opciones_semaforo(opciones)
    seleccionados = Array(params[:semaforo_recomendacion]).map(&:to_s)

    safe_join(opciones.map do |clave, (titulo, icono)|
      checkbox = check_box_tag(
        'semaforo_recomendacion[]',
        clave,
        seleccionados.include?(clave.to_s),
        id: "semaforo_recomendacion_#{titulo.parameterize}"
      )

      contenido = tag.span(
        tag.i(class: "#{icono}-ev-icon"),
        title: titulo,
        class: "btn-zona-#{clave} btn-title"
      )

      tag.label(safe_join([
        checkbox,
        tag.span(contenido, class: 'mx-1')
      ]))
    end)
  end

  def checkboxCriteriosPeces(cat, ico = false, titulo = false)
    elementos = []
    elementos << tag.h6(tag.strong(titulo)) if titulo

    cat.each do |clave, valores|
      filtros = Array(params[clave]).map(&:to_s)

      valores.each do |edo, id|
        edo_p = edo.parameterize
        next if %w[sin-datos no-aplica].include?(edo_p)

        identificador = "#{clave}_#{edo_p}"

        checkbox = check_box_tag(
          "#{clave}[]",
          id,
          filtros.include?(id.to_s),
          id: identificador,
          class: 'custom-control-input'
        )

        contenido = ico ? tag.i(class: "#{edo_p}-ev-icon") : edo

        etiqueta = tag.label(
          tag.span(
            tag.span(
              contenido,
              title: edo,
              class: ico ? 'btn-title' : ''
            ),
            class: 'mx-1'
          ),
          class: "#{clave} custom-control-label",
          for: identificador
        )

        elementos << tag.div(
          safe_join([checkbox, etiqueta]),
          class: 'custom-control custom-switch'
        )
      end
    end

    safe_join(elementos)
  end

  def dibujaZonasPez(c, i)
    valor = @pez.valor_zonas[i]

    tag.span(
      safe_join([
        tag.i(class: "#{valorAIcono(valor)}-ev-icon"),
        tag.b(c[:tipo_propiedad])
      ]),
      class: "btn-zona btn-zona-#{valor}",
      'tooltip-title' => c[:nombre]
    )
  end

  def muestraCertificacion
    safe_join(@pez.criterio_propiedades.pesquerias.map do |p|
      enlace = link_to(
        tag.i(class: 'certificacion-ev-icon'),
        'http://comepesca.com/conoce-comepesca/#directorio-comercial',
        target: '_blank',
        rel: 'noopener noreferrer',
        class: 'btn btn-xs btn-basica btn-zona-star btn-title'
      )

      descripcion = tag.em(
        safe_join([
          tag.strong(p.nombre_propiedad),
          tag.br,
          tag.small(p.descripcion)
        ]),
        class: 'popover-certificacion'
      )

      safe_join([enlace, descripcion])
    end)
  end

  def filtrosUsados
    filtros_usados = []

    grupos = params[:grupos_iconicos] || []

    @grupos.each do |taxon|
      next unless grupos.include?(taxon.id.to_s)

      filtros_usados << tag.span(
        tag.i(class: "#{taxon.nombre_cientifico.parameterize}-ev-icon"),
        title: taxon.nombre_comun_principal,
        class: 'btn-title'
      )
    end

    seleccionados = params[:semaforo_recomendacion] || []

    semaforo = {
      v: ['Recomendable', 'semaforo-recomendable'],
      a: ['Poco recomendable', 'semaforo-moderado'],
      r: ['Evita', 'semaforo-evita'],
      star: ['Pesquerías que hacen esfuerzos para ser sustentables', 'certificacion'],
      sn: ['Especies sin datos', 'semaforo-no-datos']
    }

    semaforo.each do |k, v|
      next unless seleccionados.include?(k.to_s)

      filtros_usados << tag.span(
        tag.i(class: "btn-zona btn-zona-#{k} #{v[1]}-ev-icon"),
        title: v[0],
        class: 'btn-title'
      )
    end

    [:zonas, :tipo_vedas, :tipo_capturas, :procedencias, :cnp, :edo_cons].each do |f|
      filtros = params[f]
      next unless filtros.present? && filtros.any?

      case f
      when :edo_cons
        ids = Array(filtros).map(&:to_i)

        if @filtros[f].present?
          @filtros[f].each do |_, valores|
            valores.each do |catalogo|
              next unless ids.include?(catalogo.id)

              filtros_usados.unshift(
                tag.span(
                  tag.i(class: "#{catalogo.descripcion.estandariza}-ev-icon"),
                  title: catalogo.descripcion,
                  class: 'btn-title'
                )
              )
            end
          end
        end
      else
        valores = if [:zonas, :cnp].include?(f)
                    @filtros[f]
                  else
                    @filtros[f].map { |k| [k.nombre_propiedad, k.id] }
                  end

        valores.each do |edo, id|
          next if %w[sin-datos no-aplica].include?(edo.parameterize)
          next unless filtros.include?(id.to_s)

          filtros_usados << tag.i(
            edo,
            title: edo,
            class: "#{f} btn-title btn-default"
          )
        end
      end
    end

    grupo = params[:grupos] || ''

    @filtros[:grupos].each do |g|
      next unless g.id == grupo.to_i

      filtros_usados << tag.span(
        tag.i(g.nombre_propiedad, class: 'label label-primary'),
        title: 'Grupo seleccionado',
        class: 'btn-title'
      )
    end

    if params[:nombre].present?
      filtros_usados << tag.span(
        tag.i(params[:nombre], class: 'label label-primary'),
        title: 'Taxón seleccionado',
        class: 'btn-title'
      )
    end

    safe_join(filtros_usados, ' | ')
  end

  def valorAColor valor
    color = case valor
            when -10..4 then "v"
            when 5..19 then "a"
            else "r"
            end
    color
  end

  def valorAIcono valor
    clase = case valor
            when "v" then "semaforo-recomendable"
            when "a" then "semaforo-moderado"
            when "r" then "semaforo-evita"
            when "s" then "semaforo-no-datos"
            when "n" then "block"
            else ""
            end
    clase
  end

end
