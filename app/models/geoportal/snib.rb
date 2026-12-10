class Geoportal::Snib < GeoportalAbs

  self.table_name = 'snib'

  attr_accessor :resp, :params, :campo_tipo_region
  attr_accessor :registros, :kml

  COLECCION_NATURALISTA = [5]
  COLECCION_SNIB = [1,2,3,4]

  # Regresa todas las especies que coincidan con el tipo de region y id seleccionado
  def especies
    tipo_region_a_llave_foranea

    self.resp = Rails.cache.fetch("br_#{params[:tipo_region]}_#{params[:region_id]}", expires_in: DuracionCache.parse(CONFIG.cache.busquedas_region)) do
      consulta_especies_por_region
    end
  end

  # Borra el cache de las especies por region
  def borra_cache_especies
    Rails.cache.delete("br_#{params[:tipo_region]}_#{params[:region_id]}") if Rails.cache.exist?("br_#{params[:tipo_region]}_#{params[:region_id]}")
  end

  # Regresa todos los ejemplares que coincidan con el tipo de region,region id y idcat
  def ejemplares
    tipo_region_a_llave_foranea
    
    # Hace el query en vivo, ya que es una cantidad relativamente pequeña de ejemplares
    if campo_tipo_region.present? && params[:region_id].present? 
      self.resp = consulta_ejemplares_por_region
    else  # Lo guarda en cache cuando no escogio una region en especifico
      self.resp = Rails.cache.fetch("br_#{params[:catalogo_id]}_#{params[:tipo_region]}_#{params[:region_id]}", expires_in: DuracionCache.parse(CONFIG.cache.busquedas_region)) do
        consulta_ejemplares_por_region
      end
    end
  end

  # Borra el cache de los ejemplares
  def borra_cache_ejemplares
    Rails.cache.delete("br_#{params[:catalogo_id]}_#{params[:tipo_region]}_#{params[:region_id]}") if Rails.cache.exist?("br_#{params[:catalogo_id]}_#{params[:tipo_region]}_#{params[:region_id]}")
  end  

  # Regresa la información asociada a un ejemplar por medio de su ID
  def ejemplar
    if params[:ejemplar_id].present?
      if ejemplar = Geoportal::Snib.where(id: params[:ejemplar_id]).first
        self.resp = { estatus: true, resultados: [ejemplar] }
      else
        self.resp = { estatus: false, msg: 'No se encontro información con el ID proporcionado' }
      end
    end
  end
  
  # Actualiza el idnombrecatvalido de las infraespecies para cambiarlo por su especie correspondiente y asigna la especie valida de acuerdo a catalogocentralizado
  def self.actualiza_idnombrecatvalido
    ids = Geoportal::Snib.all.select(:idnombrecatvalido).where("idnombrecatvalido IS NOT NULL").group(:idnombrecatvalido).map(&:idnombrecatvalido).sort
    ids_count = ids.length
    Rails.logger.debug "Taxones a correr: #{ids_count}"

    ids.each_with_index do |catalogo_id, index|
      #next if index < 64088
      Rails.logger.debug "Index: #{index+1} de #{ids_count}"
      next unless scat = Scat.where(catalogo_id: catalogo_id).first
      next unless t = scat.especie
      infraespecies = %w(subespecie variedad raza forma)

      if infraespecies.include?(t.categoria_taxonomica.nombre_categoria_taxonomica)
        next unless especie = Especie.joins(:categoria_taxonomica).where(id: t.ancestry_ascendente_obligatorio.split(',').reject { |c| c.empty? }).
        where("#{CategoriaTaxonomica.attribute_alias(:nombre_categoria_taxonomica)}='especie'").first
        especie = especie.dame_taxon_valido
      else
        next if t.estatus == 2
        especie = t.dame_taxon_valido
      end
      
      next unless especie
      next unless scat = especie.scat
      Rails.logger.debug "Original: #{catalogo_id} ---> #{scat.catalogo_id}"
      Geoportal::Snib.where(idnombrecatvalido: catalogo_id).update_all(idnombrecatvalido: scat.catalogo_id)

    end
  end

  # Guarda el archivo debajo de geodata para un posterior uso, se puede consumir al vuelo a la hora de generarlos
  def guarda_registros
    valida_registros
    return resp unless resp[:estatus]
    equivalencias = { 'naturalista' => { tipo_coleccion: COLECCION_NATURALISTA, archivo: 'observaciones-naturalista-' }, 'snib' => { tipo_coleccion: COLECCION_SNIB, archivo: 'ejemplares-snib-' }}
    tipo_coleccion = equivalencias[params[:coleccion]][:tipo_coleccion]

    case params[:coleccion]
    when 'naturalista', 'snib'
      colecciones = Rails.cache.fetch("br_#{params[:catalogo_id]}__")[:resultados].try(:keys)
      
      unless (colecciones & tipo_coleccion).any?
        # TODO: este if no tiene sentido de ir, es una aberracion hasta que sepamos modificar las apps
        if params[:coleccion] == 'naturalista' && params[:formato] == 'mapa-app'
          return self.resp = { estatus: true, registros: [[]] }
        else
          return self.resp = { estatus: false, msg: "No tiene registros en el cache: br_#{params[:catalogo_id]}__" } unless (colecciones & tipo_coleccion).any?
        end
      end

      case params[:formato]
      when 'json'
        carpeta = carpeta_geodatos
        nombre = "#{equivalencias[params[:coleccion]][:archivo]}#{params[:taxon].nombre_cientifico.estandariza}"
        ruta_archivo = ruta_geodatos(carpeta, nombre, params[:formato])
        
        # Si el archivo existe entonces ya no se consulta a la base ni se crea
        unless File.exist?(ruta_archivo)
          self.registros = Geoportal::Snib.where(idnombrecatvalido: params[:catalogo_id], tipocoleccion: tipo_coleccion)
          archivo = File.new(ruta_archivo, 'w+')
          archivo.puts registros.to_json
          archivo.close
        end
        
        self.resp = { estatus: true, ruta_archivo: ruta_archivo }
      when 'kml'
        carpeta = carpeta_geodatos
        nombre = "#{equivalencias[params[:coleccion]][:archivo]}#{params[:taxon].nombre_cientifico.estandariza}"
        ruta_archivo = ruta_geodatos(carpeta, nombre, params[:formato])
        
        # Si el archivo existe entonces ya no se consulta a la base ni se crea
        unless File.exist?(ruta_archivo)
          self.registros = Geoportal::Snib.where(idnombrecatvalido: params[:catalogo_id], tipocoleccion: tipo_coleccion)
          archivo = File.new(ruta_archivo, 'w+')
          to_kml
          archivo.puts kml
          archivo.close
        end
        
        self.resp = { estatus: true, ruta_archivo: ruta_archivo }
      when 'kmz'
        carpeta = carpeta_geodatos
        nombre = "#{equivalencias[params[:coleccion]][:archivo]}#{params[:taxon].nombre_cientifico.estandariza}"
        ruta_archivo = ruta_geodatos(carpeta, nombre, params[:formato])

        # Si el archivo existe entonces ya no se consulta a la base ni se crea
        unless File.exist?(ruta_archivo)
          ruta_kml = ruta_geodatos(carpeta, nombre, 'kml')
          unless File.exist?(ruta_kml)
            self.registros = Geoportal::Snib.where(idnombrecatvalido: params[:catalogo_id], tipocoleccion: tipo_coleccion)
            archivo = File.new(ruta_kml, 'w+')
            to_kml
            archivo.puts kml
            archivo.close
          end
          kmz(ruta_archivo.delete_suffix(".kmz"))
        end

        self.resp = { estatus: true, ruta_archivo: ruta_archivo }
      when 'mapa-app'
        self.registros = []
        
        (colecciones & tipo_coleccion).each do |col|
          self.registros << Rails.cache.fetch("br_#{params[:catalogo_id]}__")[:resultados][col]
        end
        
        return self.resp = { estatus: true, registros: registros.flatten(1) }
      else
        return self.resp = { estatus: false, msg: "No tiene el formato correcto de descarga" }
      end

    else
      return self.resp = { estatus: false, msg: 'Opción inválida del tipo de registro' }
    end

    Rails.logger.debug "Guardo ejempalres con catalogo_id: #{params[:catalogo_id]}, colección: #{params[:coleccion]}"
  end

  def tiene_registros?
    valida_registros
    return unless resp[:estatus]
    return self.resp = { estatus: true } unless params[:coleccion]

    colecciones = Rails.cache.fetch("br_#{params[:catalogo_id]}__")[:resultados].try(:keys)
    tipo = { 'naturalista' => COLECCION_NATURALISTA, 'snib' => COLECCION_SNIB }[params[:coleccion].to_s.downcase]
    existen = tipo.present? && (Array(colecciones) & tipo).any?
    self.resp = { estatus: existen }
  end


  private

  def consulta_especies_por_region
    resultados = Geoportal::Snib.select('idnombrecatvalido, COUNT(*) AS nregistros').group(:idnombrecatvalido).order('nregistros DESC')
    
    if campo_tipo_region.present? && params[:region_id].present?
      resultados = resultados.where("#{campo_tipo_region} = ?", params[:region_id])
    elsif campo_tipo_region.present?  # Cuando es el conteo general por alguna division politica
      resultados = resultados.where("#{campo_tipo_region} IS NOT NULL") 
    end

    if resultados.length > 0
      { estatus: true, resultados: resultados.map{ |r| {r.idnombrecatvalido => r.nregistros} }.reduce({}, :merge) }
    else
      { estatus: false, msg: 'Sin resultados en esta región' }
    end
  end  

  # Regresa todos los ejemplares de la especie seleccionada, de una forma simplificada
  def consulta_ejemplares_por_region
    resultados = Geoportal::Snib.select(:id, :latitud, :longitud, :tipocoleccion).where(idnombrecatvalido: params[:catalogo_id])

    if campo_tipo_region.present? && params[:region_id].present?
      resultados = resultados.where("#{campo_tipo_region} = ?", params[:region_id])
    elsif campo_tipo_region.present?  # Cuando son los registros de alguna division politica en particular
      resultados = resultados.where("#{campo_tipo_region} IS NOT NULL") 
    end

    return { estatus: false, msg: 'Sin resultados' } unless resultados.any?
    ejemplares = {}

    resultados.each do |r|
      ejemplares[r.tipocoleccion] = [] unless ejemplares[r.tipocoleccion].present?
      ejemplares[r.tipocoleccion] << [r.longitud, r.latitud, r.id]
    end
    
    { estatus: true, resultados: ejemplares } 
  end
  
  # Regresa la llave foranea dependiendo el tipo de region
  def tipo_region_a_llave_foranea
    case params[:tipo_region]
    when 'estado'
      self.campo_tipo_region = 'entid'
    when 'municipio'
      self.campo_tipo_region = 'munid'
    when 'anp'
      self.campo_tipo_region = 'anpid'
    when 'ecorregion'
      self.campo_tipo_region = 'ecorid'
    else  
      self.campo_tipo_region = nil
    end 
  end

  # Validacion de los registros de la especie
  def valida_registros
    # Vemos la existencia del cache la primera vez, en caso de no existir consultamos en vivo
    ejemplares unless Rails.cache.exist?("br_#{params[:catalogo_id]}__")
    
    return self.resp = { estatus: false, msg: "No existe el cache: br_#{params[:catalogo_id]}__" } unless Rails.cache.exist?("br_#{params[:catalogo_id]}__")
    return self.resp = { estatus: false, msg: "Respuesta erronea del cache: br_#{params[:catalogo_id]}__" } unless Rails.cache.fetch("br_#{params[:catalogo_id]}__")[:estatus]
    self.resp = { estatus: true }
  end 

  # REVISADO: Crea o devuleve la capreta de los geodatos
  def carpeta_geodatos
    id = params[:taxon].id.to_s

    unless id.match?(/\A[1-9][0-9]*\z/)
      raise ArgumentError, 'Identificador de taxon invalido'
    end

    base = Rails.root.join('public', 'geodatos')
    FileUtils.mkdir_p(base, mode: 0755)

    carpeta = base.realpath.join(id)

    if carpeta.symlink?
      raise ArgumentError, 'Directorio geografico invalido'
    end

    FileUtils.mkdir_p(carpeta, mode: 0755)
    carpeta
  end

  def ruta_geodatos(carpeta, nombre, formato)
    unless %w[json kml kmz].include?(formato)
      raise ArgumentError, 'Formato geografico invalido'
    end

    if nombre.blank? || nombre.include?('/') ||
       nombre.include?("\\") || nombre.include?("\0") ||
       %w[. ..].include?(nombre)
      raise ArgumentError, 'Nombre de archivo invalido'
    end

    ruta = carpeta.join("#{nombre}.#{formato}")

    if ruta.symlink?
      raise ArgumentError, 'Archivo geografico invalido'
    end

    ruta.to_s
  end

  # REVISADO: Transforma los ejemplares del SNIB a kml
  def to_kml
    h = HTMLEntities.new  # Para codificar el html y no marque error en el KML
    nombre_cientifico = h.encode(params[:taxon].nombre_cientifico)
    nombre_comun = h.encode(params[:taxon].nom_com_prin(true))
    nombre = nombre_comun.present? ? "<b>#{nombre_comun}</b> <i>(#{nombre_cientifico})</i>" : "<i><b>#{nombre_cientifico}</b></i>"

    self.kml = "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n"
    self.kml << "<kml xmlns=\"http://www.opengis.net/kml/2.2\">\n"
    self.kml << "<Document>\n"
    self.kml << "<Style id=\"normalPlacemark\">\n"
    self.kml << "<IconStyle><scale>1.5</scale>\n"
    self.kml << "<Icon>\n"
    self.kml << "<href>https://maps.google.com/mapfiles/kml/paddle/red-blank.png</href>\n"
    self.kml << "</Icon>\n"
    self.kml << "</IconStyle>\n"
    self.kml << "</Style>\n"

    registros.each do |registro|
      self.kml << "<Placemark>\n"
      self.kml << "<description>\n"
      self.kml << "<![CDATA[\n"
      self.kml << "<div>\n"
      self.kml << "<h4>\n"
      self.kml << "<a href=\"#{CONFIG.enciclovida_url}/especies/#{params[:taxon].id}\">#{nombre}</a>\n"
      self.kml << "</h4>\n"
      self.kml << "<dl>\n"

      self.kml << "<dt>Localidad</dt> <dd>#{registro.localidad}</dd>\n"
      self.kml << "<dt>Municipio</dt> <dd>#{registro.municipiomapa}</dd>\n"
      self.kml << "<dt>Estado</dt> <dd>#{registro.estadomapa}</dd>\n"
      self.kml << "<dt>País</dt> <dd>#{registro.paismapa}</dd>\n"
      self.kml << "<dt>Fecha</dt> <dd>#{registro.fechacolecta}</dd>\n"
      self.kml << "<dt>Nombre del colector</dt> <dd>#{registro.colector}</dd>\n"
      self.kml << "<dt>Colección</dt> <dd>#{registro.coleccion}</dd>\n"
      self.kml << "<dt>Institución</dt> <dd>#{registro.institucion}</dd>\n"
      self.kml << "<dt>País de la colección</dt> <dd>#{registro.paiscoleccion}</dd>\n"

      if registro.proyecto.present? && registro.urlproyecto.present?
        self.kml << "<dt>Proyecto:</dt> <dd><a href=\"#{registro.urlproyecto}\">#{registro.proyecto}</a></dd>\n"
      else
        self.kml << "<dt>Proyecto:</dt> <dd>#{registro.proyecto}</dd>\n"
      end

      self.kml << "</dl>\n"

      self.kml << "<span><text>Más información: </text><a href=\"http://#{registro.urlejemplar}\">consultar</a></span>\n"

      self.kml << "</div>\n"
      self.kml << "]]>\n"
      self.kml << "</description>\n"
      self.kml << '<styleUrl>#normalPlacemark</styleUrl>'
      self.kml << "<Point>\n<coordinates>\n#{registro.longitud},#{registro.latitud}\n</coordinates>\n</Point>\n"
      self.kml << "</Placemark>\n"
    end

    self.kml << "</Document>\n"
    self.kml << '</kml>'
  end

  # REVISADO: Comprime el kml a kmz
 def kmz(ruta)
    archivo_kmz = "#{ruta}.kmz"
    Zip::File.open(archivo_kmz, create: true) do |zipfile|
      zipfile.add(File.basename("#{ruta}.kml"), "#{ruta}.kml")
    end
  end
end