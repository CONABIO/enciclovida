module BusquedasHelper

  # Opciones default para el bootstrap-select plugin
  @@opciones = { class: 'selectpicker form-control form-group', 'data-live-search-normalize': true, 'data-live-search': true, 'data-selected-text-format': 'count', 'data-select-all-text': 'Todos', 'data-deselect-all-text': 'Ninguno', 'data-actions-box': true, 'data-none-results-text': 'Sin resultados para {0}', 'data-count-selected-text': '{0} seleccionados', title: '- - Selecciona - -', multiple: true, 'data-sanitize': false }

  # REVISADO: Filtros para los grupos icónicos en la búsqueda avanzada vista general
  def radioGruposIconicos(resultados = false)
    def arma_span(taxon)
      "<label>#{radio_button_tag('id_gi', taxon.id, params[:id_gi].to_i === taxon.id, id: "id_gi_#{taxon.id}")}<span class='mx-1'><span title='#{taxon.nombre_comun_principal}' class='#{taxon.nombre_cientifico.parameterize}-ev-icon btn-title'></span></span></label>"
    end

    radios = ''
    radios << '<div class="col-12">'
    radios << '<h6><strong>Animales</strong></h6>'
    @filtros[:animales].each do |taxon|  # Para tener los grupos ordenados
      radios << arma_span(taxon)
    end
    radios << '</div>'
    radios << '<div class="w-100"></div>' if resultados

    radios << '<div class="col-12">'
    radios << '<h6><strong>Plantas y hongos</strong></h6>'
    @filtros[:plantas].each do |taxon|  # Para tener los grupos ordenados
      radios << arma_span(taxon)
    end
    radios << '</div>'
    radios << '<div class="w-100"></div>' if resultados

    "<div class='row'>#{radios}</div>"
  end

  # REVISADO: Filtros para categorías de riesgo y comercio internacional
  def checkboxEstadoConservacion(opciones={})
    selected = (params[:edo_cons].present? && params[:edo_cons].any?) ? params[:edo_cons] : []
    opc = @@opciones.merge(opciones)
    options = @filtros[:nom_cites_iucn_todos].map{ |k,v| [t(k), v.map{ |val| [val.descripcion.gsub('-eval',''), val.id, { class: "#{val.descripcion.estandariza}-ev-icon f-fuentes" }] }] }
    select_tag('edo_cons', grouped_options_for_select(options, selected), opc)
  end

  # REVISADO: Filtros para Tipos de distribuciónes
  def checkboxTipoDistribucion(opciones={})
    selected = (params[:dist].present? && params[:dist].any?) ? params[:dist] : []
    opc = @@opciones.merge(opciones)
    options = @filtros[:tipos_distribuciones].map{ |d| [d.descripcion, d.id, { class: "#{d.descripcion.estandariza}-ev-icon f-fuentes" }] }
    select_tag('dist', options_for_select(options, selected), opc)
  end

  # REVISADO: Filtros para Especies prioritarias para la conservación
  def checkboxPrioritaria(opciones = {})
    selected = params[:prior].present? && params[:prior].any? ? params[:prior] : []
    opc = @@opciones.merge(opciones)

    grupo1 = Array.wrap(@filtros[:prioritarias]).map do |p|
      [ p.descripcion, p.id, { class: "#{p.descripcion.estandariza}-ev-icon f-fuentes" } ]
    end
    grupo2 = Array.wrap(@filtros[:prioritarias_conabio]).map do |p|
      [ p.descripcion, p.id, { class: "#{p.descripcion.estandariza}-ev-icon f-fuentes" } ]
    end

    grouped = [
      ['Prioritarias DOF 2014', grupo1],
      ['Prioritarias CONABIO 2012', grupo2],
    ]
     select_tag('prior', grouped_options_for_select(grouped, selected), opc)
    
  end
  # REVISADO: Filtros para estatus taxonómico en la busqueda avanzada
  def checkboxSoloValidos
    "<label for='estatus'><span title='Solo válidos/aceptados'>Solo válidos/aceptados</span></label> #{check_box_tag('estatus[]', 2, params[:estatus].present? ? true: false, id: "estatus_2", class:'form-control')}"
  end

  def selectUsos(opciones={})
    selected = (params[:uso].present? && params[:uso].any?) ? params[:uso] : []
    opc = @@opciones.merge(opciones)
    options = @filtros[:usos].map{ |u| [u.descripcion, "#{u.nivel1}-#{u.nivel2}-#{u.nivel3}-#{u.nivel4}-#{u.nivel5}-#{u.nivel6}-#{u.nivel7}", { class: "f-fuentes" }] }
    select_tag('uso', options_for_select(options, selected), opc)
  end

  def selectAmbiente(opciones={})
    selected = (params[:ambiente].present? && params[:ambiente].any?) ? params[:ambiente] : []
    opc = @@opciones.merge(opciones)
    options = @filtros[:ambientes].map{ |a| [a.descripcion, a.id, { class: "#{a.descripcion.estandariza}-ev-icon f-fuentes" }] }
    select_tag('ambiente', options_for_select(options, selected), opc)
  end

  def selectDistribuciones(opciones={})
    selected = (params[:reg].present? && params[:reg].any?) ? params[:reg] : []
    opc = @@opciones.merge(opciones)
    options = @filtros[:distribuciones].map{ |k,v| [t("regiones.#{k.estandariza}"), v.map{ |val| [k.estandariza == 'estado' ? t("estados.#{val.nombre_region.estandariza}", default: val.nombre_region) : t("ecorregiones-marinas.#{val.nombre_region.estandariza}", default: val.nombre_region), val.id, { class: "#{val.nombre_region.estandariza}-ev-icon f-fuentes" }] }] }
    select_tag('reg', grouped_options_for_select(options, selected), opc)
  end

  def selectFormaCrecimiento(opciones={})
    selected = (params[:forma].present? && params[:forma].any?) ? params[:forma] : []
    opc = @@opciones.merge(opciones)
    options = @filtros[:formas_crecimiento].map{ |u| [u.descripcion, "#{u.nivel1}-#{u.nivel2}-#{u.nivel3}-#{u.nivel4}-#{u.nivel5}-#{u.nivel6}-#{u.nivel7}", { class: "f-fuentes" }] }
    select_tag('forma', options_for_select(options, selected), opc)
  end

  def selctPorPagina
    selected = params[:por_pagina].present? ? params[:por_pagina] : []
    select_tag :por_pagina, options_for_select(Busqueda::POR_PAGINA.map{|v| [v, v]}, selected), :class => 'busquedas form-control'
  end

  # Si la búsqueda ya fue realizada y se desea generar un checklist, unicamente se añade un parametro extra y se realiza la búsqueda as usual
  def checklist(datos)
    if datos[:totales] > 0
      sin_page_per_page = datos[:request].split('&').map{|attr| attr if !attr.include?('pagina=')}
      peticion = sin_page_per_page.compact.join('&')
      peticion << "&por_pagina=#{datos[:totales]}&checklist=1"
    else
      ''
    end
  end

  # Para las descargas
  def campoCorreo(tipo_descarga='')
    return if tipo_descarga == 'checklist'
    html = ''

    if usuario_signed_in?
      html << hidden_field_tag('correo', current_usuario.email, id: nil)
    else
      html << label_tag('correo', 'Correo electrónico ', class: 'control-label')
      html << text_field_tag('correo', nil, class: 'form-control', placeholder: 'correo ...', id: nil)
    end

    html.html_safe
  end

  # El boton de las descargas
  def botonDescarga(tipo_descarga)
    if usuario_signed_in? || tipo_descarga == 'checklist'
      "<button type='button' class='btn btn-success boton-descarga'>Enviar</button>".html_safe  
    else
      "<button type='button' class='btn btn-success boton-descarga' disabled='disabled'>Enviar</button>".html_safe
    end
  end

  # Los checkbox para que el usuario decida que descargar, se ocupa en descarga de busqueda basica, avanzada, por region y el checklist
  def camposDescarga(tipo_descarga=nil) 
  # Cache los parámetros
  f_desc_params = params[:f_desc]
  
  # Predefinir campos comunes
  common_fields = [
    [:x_tipo_distribucion, 'Tipo de distribución'],
    [:x_cat_riesgo, 'Categorías de riesgo y comercio internacional'],
    [:x_ambiente, 'Ambiente'],
    [:x_nombres_comunes, 'Nombres comunes'],
    [:x_bibliografia, 'Bibliografía'],
    [:x_conservación, 'Especies prioritarias para la conservación']
  ]
  
  # Agregar campos específicos
  case tipo_descarga
  when 'avanzada', 'region'
    common_fields += [
      [:x_col_basicas, 'Columnas basicas'],
      [:x_usos, 'Usos y Agrobiodiversidad'],
      [:x_taxa_sup, 'Taxonomía superior']
    ]
  when 'checklist'
    common_fields += [
      [:x_estatus, 'Solo válidos/aceptados'],
      [:x_distribucion, 'Distribución (reportada en literatura)'],
      [:x_residencia, 'Categoría de residencia (aves)'],
      [:x_formas, 'Formas de crecimiento (plantas)'],
      [:x_interaccion, 'Interacciones biológicas']
    ]
  end
  
  # Construir checkboxes de manera eficiente
  checkboxes = common_fields.map do |field, label|
    field_str = field.to_s
    field_id = "f_#{tipo_descarga}_#{field_str}"
    
    if field_str == 'x_col_basicas'
      # Campo oculto siempre seleccionado
      check_box_tag('f_desc[]', field, true, style: 'display: none;', id: field_id)
    else
      # Determinar estado del checkbox
      checked = if field_str == 'x_conservación'
                  false  # Siempre seleccionado
                elsif f_desc_params
                  Array(f_desc_params).include?(field_str)
                else
                  false
                end
      
      # Usar tag.span para mejor rendimiento
      content_tag(:div, class: 'custom-control custom-switch') do
        check_box_tag('f_desc[]', field, checked, class: "custom-control-input", id: field_id) +
        content_tag(:label, label, class: 'custom-control-label', for: field_id)
      end
    end
  end
  
  safe_join(checkboxes)
end

  # Despliega el checklist
  def generaChecklist(taxon)

    html_checklist = +''
    nombre_cientifico = "<text class='f-nom-cientifico-checklist'>#{link_to(taxon.nombre_cientifico, especie_url(taxon), target: :_blank)}</text>"

    unless taxon.especie_o_inferior?
      cat = taxon.nombre_categoria_taxonomica
      html_checklist << "<text class='f-categoria-taxonomica-checklist'>#{ERB::Util.html_escape(cat)}</text> #{nombre_cientifico}"
      html_checklist << " #{ERB::Util.html_escape(taxon.nombre_autoridad)}"
    else
      html_checklist << nombre_cientifico
      html_checklist << " #{ERB::Util.html_escape(taxon.nombre_autoridad)}"
      bibliografiaNombreChecklist(taxon, html_checklist)

      html_checklist << '<div>'
      huesped_hospedero = sinonimosBasonimoChecklist(taxon, html_checklist)
      cats_riesgo = catalogoEspecieChecklist(taxon, html_checklist)
      distribucionChecklist(taxon, true, html_checklist)
      nombresComunesChecklist(taxon, html_checklist)
      html_checklist << huesped_hospedero if huesped_hospedero.present?
      html_checklist << cats_riesgo if cats_riesgo.present?
      html_checklist << '</div>'
    end

    html_checklist
  end

  # Devuelve los nombres comunes agrupados por lengua, solo de catalogos
  def nombresComunesChecklist(taxon, html_checklist)
    return unless params[:f_desc].present?
    return unless params[:f_desc].include?('x_nombres_comunes')

    nombres = taxon.dame_nombres_comunes_catalogos
    return '' unless nombres.any?
    html = "<label class='etiqueta-checklist'>Nombre(s) común(es):</label> "

    nombres_completos = []
    nombres.each do |hash_nombres|
      lengua = hash_nombres.keys.first
      nombres_completos << "<span>#{ERB::Util.html_escape(hash_nombres[lengua].uniq.sort.join(', '))} <sub>(#{ERB::Util.html_escape(lengua)})</sub></span>"
    end

    html << nombres_completos.join('; ') + '.' if nombres_completos.any?
    html_checklist << "<p class='m-0'>#{html}</p>"
  end

  # Devuelve una lista de sinónimos y basónimos
  def sinonimosBasonimoChecklist(taxon, html_checklist)
    sinonimos_basonimo = {sinonimos: [], basonimo: [], hospedero: [], parasito: []}

    estatus_permitidos = []
    if !params[:f_check].present? || !params[:f_check].include?('val')
      estatus_permitidos << 1
      estatus_permitidos << 2
    end

    if params[:f_desc].present? && params[:f_desc].include?('x_interaccion')
      estatus_permitidos << 7
    end

    # Retorna en caso de solo ser validos
    return unless estatus_permitidos.any?

    taxon.especies_estatus.each do |estatus|
      next unless estatus_permitidos.include?(estatus.estatus_id)
      next unless taxon_estatus = estatus.especie

      nombre_cientifico = "<text class='f-sinonimo-basonimo-checklist'>#{ERB::Util.html_escape(taxon_estatus.nombre_cientifico)}</text> #{ERB::Util.html_escape(taxon_estatus.nombre_autoridad)}"

      case estatus.estatus_id
      when 1
        sinonimos_basonimo[:sinonimos] << nombre_cientifico
      when 2
        sinonimos_basonimo[:basonimo] << nombre_cientifico
      when 7
        nombre_cientifico = "<text class='f-nom-cientifico-checklist'>#{ERB::Util.html_escape(taxon_estatus.nombre_cientifico)}</text>"
        regiones = distribucionChecklist(taxon_estatus, false)

        if regiones.present? && regiones.any?
          if taxon.ancestry_ascendente_directo.include?(',213407,')  # Chordata equivale a parásito
            sinonimos_basonimo[:parasito] << "#{nombre_cientifico} <sub>(#{ERB::Util.html_escape(regiones.join(', '))})</sub>"
          elsif taxon.ancestry_ascendente_directo.include?(',132386,') || taxon.ancestry_ascendente_directo.include?(',132387,')  # Acantocephala o Platyhelminthes equivale a hospedero
            sinonimos_basonimo[:hospedero] << "#{nombre_cientifico} <sub>(#{ERB::Util.html_escape(regiones.join(', '))})</sub>"
          end
        else
          if taxon.ancestry_ascendente_directo.include?(',213407,')  # Chrodata equivale a parásito
            sinonimos_basonimo[:parasito] << nombre_cientifico
          elsif taxon.ancestry_ascendente_directo.include?(',132386,') || taxon.ancestry_ascendente_directo.include?(',132387,')  # Acantocephala o Platyhelminthes equivale a hospedero
            sinonimos_basonimo[:hospedero] << nombre_cientifico
          end
        end  # End if regiones.any?
      end  # End when 7
    end

    if sinonimos_basonimo[:basonimo].any?
      html_checklist << "<p class='m-0'><label class='etiqueta-checklist'>Basónimo:</label> #{sinonimos_basonimo[:basonimo].join('; ')}</p>"
    end

    if sinonimos_basonimo[:sinonimos].any?
      html_checklist << "<p class='m-0'><label class='etiqueta-checklist'>Sinónimo(s):</label> #{sinonimos_basonimo[:sinonimos].join('; ')}</p>"
    end

    huesped_hospedero = if sinonimos_basonimo[:parasito].any?
                          "<p class='mt-4'><label class='etiqueta-checklist'>Interacciones biológicas</label></p><p><label class='etiqueta-checklist'>Parásito(s):</label> #{sinonimos_basonimo[:parasito].join('; ')}</p>"
                        elsif sinonimos_basonimo[:hospedero].any?
                          "<p class='mt-4'><label class='etiqueta-checklist'>Interacciones biológicas</label></p><p><label class='etiqueta-checklist'>Hopedero(s):</label> #{sinonimos_basonimo[:hospedero].join('; ')}</p>"
                        end

    huesped_hospedero if huesped_hospedero.present?
  end

  # Regresa el tipo de distribucion
  def tipoDistribucionChecklist(taxon)
    if params[:f_desc].present? && params[:f_desc].include?('x_tipo_distribucion')
      taxon.tipos_distribuciones.map(&:descripcion).uniq
    end
  end

  # Regresa todas las relaciones del catalogo de especies, incluye especies en riesgo
  def catalogoEspecieChecklist(taxon, html_checklist)
    catalogos_permitidos = []
    res = { catalogos: [], riesgo: { 'NOM-059-SEMARNAT 2010' => [], 'IUCN' => [], 'CITES' => [] } }

    tipo_dist = tipoDistribucionChecklist(taxon)
    res[:catalogos] = tipo_dist if tipo_dist

    catalogos_permitidos << 4 if params[:f_desc].present? && params[:f_desc].include?('x_cat_riesgo')
    catalogos_permitidos << 2 if params[:f_desc].present? && params[:f_desc].include?('x_ambiente')
    catalogos_permitidos << 16 if params[:f_desc].present? && params[:f_desc].include?('x_residencia')
    catalogos_permitidos << 18 if params[:f_desc].present? && params[:f_desc].include?('x_formas')

    if catalogos_permitidos.any?
      taxon.catalogos.each do |catalogo|
        next unless catalogos_permitidos.include?(catalogo.nivel1)

        case catalogo.nivel1
        when 4
          next unless [1,2,3].include?(catalogo.nivel2)  # Solo las categorias de riesgo y comercio

          case catalogo.nivel2
          when 1
            res[:riesgo]['NOM-059-SEMARNAT 2010'] << catalogo.descripcion
          when 2
            res[:riesgo]['IUCN'] << catalogo.descripcion
          when 3
            res[:riesgo]['CITES'] << catalogo.descripcion
          end
        else
          res[:catalogos] << catalogo.descripcion
        end
      end
    end

    if res[:catalogos].any?
      html_checklist << "<p class='etiqueta-checklist m-0'>#{ERB::Util.html_escape(res[:catalogos].join(', '))}</p>"
    end

    cats = []
    res[:riesgo].each do |k,v|
      next unless v.present?
      cats << "#{k}: #{v.join(',')}"
    end

    cats.any? ? "<p class='f-categorias-riesgo-checklist text-right m-0'>#{ERB::Util.html_escape(cats.join('; '))}</p>" : nil
  end

  def distribucionChecklist(taxon, seccion=true, html_checklist=nil)
    return unless params[:f_desc].present?
    return unless params[:f_desc].include?('x_distribucion') || params[:f_desc].include?('x_interaccion')

    regiones = taxon.regiones.map{ |r| t("estados_siglas.#{r.nombre_region.estandariza}") if r.tipo_region_id == 2 }.flatten.compact.sort
    return regiones unless seccion
    html_checklist << "<p class='m-0'><label class='etiqueta-checklist'>Distribución en México:</label> #{ERB::Util.html_escape(regiones.join(', '))}</p>" if regiones.any?
  end

  # Va imprimiendo los numeros de las bibliografias de los nombres cientificos
  def bibliografiaNombreChecklist(taxon, html_checklist)
    return unless params[:f_desc].present?
    return unless params[:f_desc].include?('x_bibliografia')
    referencias = []

    taxon.bibliografias.each do |bibliografia|
      if indice = @bibliografias.index(bibliografia.cita_completa)
        referencias << (indice+1)
      else
        @bibliografias << bibliografia.cita_completa
        referencias << @bibliografias.length
      end
    end

    html_checklist << " <sup><strong>[#{referencias.sort.map{ |r| link_to(r,"#biblio-checklist-#{r}", target: :_self) }.join(',')}]</strong></sup>" if referencias.any?
  end

  # Imprime las bibliografias al final
  def bibliografiasChecklist
    return unless params[:f_desc].present?
    return unless params[:f_desc].include?('x_bibliografia')
    return unless @bibliografias.any?

    html = "<h5 class='etiqueta-checklist'>Bibliografía</h5>"

    @bibliografias.each_with_index do |bibliografia, indice|
      html << "<p id='biblio-checklist-#{indice+1}'>#{ERB::Util.html_escape(bibliografia)} <sup><strong>[#{indice+1}]</strong></sup></p>"
    end

    html.html_safe
  end
  
  def dameArbolInicial
    return unless (@taxones.present? && @taxones.any?)
    html = ''

    @taxones.each do |taxon|
      html << iteraArbol(taxon, false, 'fa-caret-up', true)
    end  

    html = "#{html}#{'</div>'*@taxones.length}"
    html.html_safe
  end 

  def iteraArbol(taxon, hojas, icono_fuente, inicial=false)
    soyHoja = taxon.conteo == 0
    icono_fuente = 'fa-genderless' if soyHoja

    # Para saber de que reino viene
    phylum_division = taxon.ancestry_ascendente_directo.split(',').include?('1') ? '1' : '0'
    
    cattax = taxon.nombre_categoria_taxonomica 
    if cattax == "phylum"
      phylum_division = '1'
    end

    busqueda_orig = inicial ? 'clas-fila-busqueda-orig' : ''

    if taxon.jres
      iconos_fuentes = ''
      taxon.jres["cons_amb_dist"].each do |fuente, titulo|
        iconos_fuentes << "<span class='btn-title caracteristica-distribucion-ambiente-taxon h2 bg-light rounded-pill' title='#{titulo}'><i class='#{fuente}-ev-icon'></i></span>"
      end  
    end
    
    caret = "<i class='fa #{icono_fuente} px-2'></i>".html_safe
    nombre = tituloNombreCientifico(taxon, { render: 'link-inline-clasificacion'}, { target: :_blank })
    especies_url = "/busquedas/resultados?nivel=%3D&cat=7#{phylum_division}00&busqueda=avanzada&id=#{taxon.id}&por_pagina=50"
    # especies = "<span>" + link_to("(#{taxon.conteo} especies)", especies_url, target: :_blank) + "</span>" if taxon.conteo > 0
    especies = "<span>" + link_to("(ver especies)", especies_url, target: :_blank) + "</span>" if taxon.conteo > 0
    span = "<button data-taxon-id='#{taxon.id}' #{'data-hoja=true' if soyHoja} type='button' class='btn btn-block btn-outline-success border-0 clas-fila my-0 px-3 py-3 rounded-sm shadow-sm text-left text-info #{busqueda_orig} nodo-taxon'>#{caret} #{nombre} #{especies} #{iconos_fuentes}</button>"
    html = "<div class='arbol-taxon ml-3'>#{span}"

    if hojas
      html << '</div>'
    else
      html
    end

  end

  def dameArbolInicialSinIndentar(taxones)
    html = ''
    taxones.each do |taxon|
      nombre = tituloNombreCientifico(taxon)
      html << "<i class='fa fa-#{html.empty? ? 'ellipsis-h' : 'long-arrow-right'} text-secondary mx-1'></i>"
      html << "<button data-toggle='modal' data-target='#modal_clasificacion_completa' data-taxon-id='#{taxon.id}' type='button' class='btn btn-sm btn-outline-info border text-left text-nowrap'>"
      html << nombre
      html << "</button>"
    end

    html.html_safe
  end

  # REVISADO: Regresa los taxones hijos del taxon en cuestion
  def dameArbolHojas
    html = ''
    return html unless @taxones

    @taxones.each do |taxon|
      html << iteraArbol(taxon, hojas=true, 'fa-caret-down')
    end

    html.html_safe
  end

  # Asigna los filtros de las especies en la busqueda por region
  def filtrosEspecies(params)
    elementos = []

    if params[:especie_id].present?
      grupo_ids = (@filtros[:animales] + @filtros[:plantas]).map do |d|
        [d.id, d.nombre_cientifico]
      end.to_h

      if grupo_ids.key?(params[:especie_id].to_i)
        nombre = grupo_ids[params[:especie_id].to_i]

        elementos << content_tag(
          :span, '',
          class: "#{nombre.estandariza}-ev-icon mx-2 btn-title",
          title: String.new(nombre.to_s)
        )
      end
    end

    if params[:dist].present? && params[:dist].any?
      dist = @filtros[:tipos_distribuciones].map do |d|
        [d.id, d.descripcion]
      end.to_h

      ids = params[:dist].map(&:to_i) & dist.keys

      ids.each do |i|
        elementos << content_tag(
          :span, '',
          class: "#{dist[i].estandariza}-ev-icon btn-title",
          title: String.new(dist[i].to_s)
        )
      end
    end

    if params[:edo_cons].present? && params[:edo_cons].any?
      edo_cons = @filtros[:nom_cites_iucn_todos].values.flatten.map do |e|
        [e.id, e.descripcion]
      end.to_h

      ids = params[:edo_cons].map(&:to_i) & edo_cons.keys

      ids.each do |i|
        elementos << content_tag(
          :span, '',
          class: "#{edo_cons[i].estandariza}-ev-icon btn-title",
          title: String.new(edo_cons[i].to_s)
        )
      end
    end

    if params[:ambiente].present? && params[:ambiente].any?
      ambiente = @filtros[:ambientes].map do |a|
        [a.id, a.descripcion]
      end.to_h

      ids = params[:ambiente].map(&:to_i) & ambiente.keys

      ids.each do |i|
        elementos << content_tag(
          :span, '',
          class: "#{ambiente[i].estandariza}-ev-icon btn-title",
          title: String.new(ambiente[i].to_s)
        )
      end
    end

    if params[:uso].present? && params[:uso].any?
      uso = @filtros[:usos].map do |u|
        ["#{u.nivel1}-#{u.nivel2}-#{u.nivel3}-#{u.nivel4}-#{u.nivel5}-#{u.nivel6}-#{u.nivel7}", u.descripcion]
      end.to_h

      ids = params[:uso] & uso.keys

      ids.each do |i|
        elementos << content_tag(
          :i, String.new(uso[i].to_s),
          class: 'btn-title mx-2',
          title: String.new(uso[i].to_s)
        )
      end
    end

    if elementos.present?
      safe_join([
        content_tag(:b, 'Filtros aplicados: '),
        safe_join(elementos)
      ])
    else
      content_tag(:b, 'No se ha aplicado ningún filtro aún')
    end
  end

  #Polinizadores
  def select_tipo_polinizador(opciones = {})
    selected = params[:tipo_polinizador].presence

    opciones_default = {
      class: 'form-control',
      id: 'tipo_polinizador_select'
    }

    opciones = opciones_default.merge(opciones)

    opciones_select = [
      ['-- Selecciona --', ''],
      ['📋 Todos', 'todos_interaccion'],
      ['🐝 Polinizadores', 'visitantes_polinizadores'],
      ['🌺 Plantas nativas néctar-políníferas ', 'plantas_meliferas']
    ]

    select_tag(
      'tipo_polinizador',
      options_for_select(opciones_select, selected),
      opciones
    )
  end

  def select_clase_polinizador(opciones = {})
    selected = params[:clase_polinizador].presence

    opciones_default = {
      class: 'form-control',
      id: 'clase_polinizador_select'
    }

    opciones = opciones_default.merge(opciones)

    opciones_select = [
      ['-- Todas las clases --', ''],
      ['🐦 Aves', 'Aves'],
      ['🐝 Insecta', 'Insecta'],
      ['🐭 Mammalia', 'Mammalia']
    ]

    select_tag(
      'clase_polinizador',
      options_for_select(opciones_select, selected),
      opciones
    )
  end

end
