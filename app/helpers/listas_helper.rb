module ListasHelper
  def despliegaLista(lista, params = {})
    columnas = Lista.valida_columnas!(lista.columnas.to_s.split(','))
    cabecera = lista.nombres_columnas(true)

    lista.datos(params)

    elementos = lista.taxones.map do |taxon|
      valores = columnas.map do |columna|
        ERB::Util.html_escape(taxon.public_send(columna).to_s)
      end

      content_tag(:li, safe_join(valores, ' <b>,</b> '.html_safe))
    end

    safe_join([
      ERB::Util.html_escape(cabecera),
      content_tag(:ol, safe_join(elementos), id: 'despliega_lista')
    ])
  end

  # Checkbox para la creacion o edicion
  def checkboxColumnas(columnas = nil)
    grupos = [
      ['Columnas generales', Lista::COLUMNAS_GENERALES, 'generales'],
      ['Categorías de riesgo y comercio internacional', Lista::COLUMNAS_RIESGO_COMERCIO, 'generales'],
      ['Categorías a exportar', Lista.columnas_categorias, 'categorias']
    ]

    elementos = []

    grupos.each do |titulo, opciones, traduccion|
      elementos << content_tag(:p, content_tag(:strong, titulo))

      opciones.each_with_index do |c, indice|
        elementos << tag.br if indice.positive? && indice.even?

        seleccionado = columnas.present? && columnas.include?(c)

        elementos << check_box_tag('columnas[]', c, seleccionado)
        elementos << " #{String.new(t("listas_columnas.#{traduccion}.#{c}").to_s)} "
      end
    end

    safe_join(elementos)
  end

  # Listas para agregar taxones
  def dameListas(listas)
    if listas.length > 0
      opciones = listas.map do |lista|
        nombre = truncate(
          String.new(lista.nombre_lista.to_s),
          length: 40,
          escape: false
        )

        total = lista.cadena_especies.present? ?
          lista.cadena_especies.split(',').count : 0

        ["#{nombre} (#{total} taxones)", lista.id]
      end

      safe_join([
        tag.br,
        content_tag(:i, 'Puedes añadir taxones a más de una lista. (tecla Ctrl)'),
        tag.br,
        select_tag(
          'listas[]',
          options_for_select(opciones),
          multiple: true,
          size: listas.length,
          style: 'width: 380px;'
        ),
        tag.br,
        tag.br
      ])
    else
      safe_join([
        tag.br,
        content_tag(:i, safe_join([
          'Aún no has creado ninguna lista. ¿Quieres ',
          link_to('crear una', new_lista_url),
          '?'
        ]))
      ])
    end
  end
end
