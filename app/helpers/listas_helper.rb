module ListasHelper

  # Acciones disponibles para una lista personal.
  def acciones_lista(lista, vista: :index)
    enlaces = []

    case vista
    when :index
      enlaces << link_to('Ver', lista_path(lista))
      enlaces << link_to('Editar', edit_lista_path(lista))
      enlaces << link_to('Descargar CSV', lista_path(lista, format: :csv))
    when :show
      enlaces << link_to('Editar', edit_lista_path(lista))
      enlaces << link_to('Descargar CSV', lista_path(lista, format: :csv))
      enlaces << link_to('Nueva lista', new_lista_path)
    when :edit
      enlaces << link_to('Ver', lista_path(lista))
      enlaces << link_to('Nueva lista', new_lista_path)
    else
      raise ArgumentError, 'Vista de lista no permitida'
    end

    enlaces << button_to(
      'Eliminar',
      lista_path(lista),
      method: :delete,
      class: 'btn btn-danger btn-sm',
      form: { class: 'd-inline-block' },
      data: { confirm: 'Estas seguro de eliminar esta lista?' }
    )

    enlaces << link_to('Mis listas', listas_path) unless vista == :index

    safe_join(enlaces, ' | ')
  end

  def despliegaLista(lista, params = {})
    columnas = Lista.valida_columnas!(lista.columnas.to_s.split(','))
    cabecera = lista.nombres_columnas(true)

    lista.datos(params)

    elementos = lista.taxones.map do |taxon|
      valores = columnas.map do |columna|
        ERB::Util.html_escape(lista.valor_columna(taxon, columna).to_s)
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
