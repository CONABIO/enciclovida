require 'digest'
require 'fileutils'

class Geoportal::Snib < GeoportalAbs

  self.table_name = 'snib'

  attr_accessor :resp, :params, :campo_tipo_region
  attr_accessor :registros, :kml

  COLECCION_NATURALISTA = [5]
  COLECCION_SNIB = [1,2,3,4]

  COLUMNAS_REGION = %w[entid munid anpid ecorid].freeze

  # Regresa todas las especies que coincidan con el tipo de region y id seleccionado
  def especies
    tipo_region_a_llave_foranea

    self.resp = fetch_cache_region("br_#{params[:tipo_region]}_#{params[:region_id]}") do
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
      self.resp = fetch_cache_region("br_#{params[:catalogo_id]}_#{params[:tipo_region]}_#{params[:region_id]}") do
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
        where(CategoriaTaxonomica.arel_table[CategoriaTaxonomica.attribute_alias(:nombre_categoria_taxonomica)].eq('especie')).first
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
    unless %w[snib naturalista].include?(params[:coleccion])
      return self.resp = { estatus: false, msg: 'Opción inválida del tipo de registro' }
    end

    unless %w[json kml kmz mapa-app].include?(params[:formato])
      return self.resp = { estatus: false, msg: 'No tiene el formato correcto de descarga' }
    end

    valida_registros
    return resp unless resp[:estatus]
    equivalencias = { 'naturalista' => { tipo_coleccion: COLECCION_NATURALISTA, archivo: 'observaciones-naturalista-' }, 'snib' => { tipo_coleccion: COLECCION_SNIB, archivo: 'ejemplares-snib-' }}
    tipo_coleccion = equivalencias[params[:coleccion]][:tipo_coleccion]

    case params[:coleccion]
    when 'naturalista', 'snib'
      colecciones = @registros_cache[:resultados].try(:keys)
      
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
        genera_geodato_con_bloqueo(ruta_archivo, ruta_archivo) do
          self.registros = Geoportal::Snib.where(idnombrecatvalido: params[:catalogo_id], tipocoleccion: tipo_coleccion)
          escribe_geodato(ruta_archivo, registros.to_json)
        end
        
        self.resp = { estatus: true, ruta_archivo: ruta_archivo }
      when 'kml'
        carpeta = carpeta_geodatos
        nombre = "#{equivalencias[params[:coleccion]][:archivo]}#{params[:taxon].nombre_cientifico.estandariza}"
        ruta_archivo = ruta_geodatos(carpeta, nombre, params[:formato])
        
        # Si el archivo existe entonces ya no se consulta a la base ni se crea
        genera_geodato_con_bloqueo(ruta_archivo, ruta_archivo) do
          self.registros = Geoportal::Snib.where(idnombrecatvalido: params[:catalogo_id], tipocoleccion: tipo_coleccion)
          to_kml
          escribe_geodato(ruta_archivo, kml)
        end
        
        self.resp = { estatus: true, ruta_archivo: ruta_archivo }
      when 'kmz'
        carpeta = carpeta_geodatos
        nombre = "#{equivalencias[params[:coleccion]][:archivo]}#{params[:taxon].nombre_cientifico.estandariza}"
        ruta_archivo = ruta_geodatos(carpeta, nombre, params[:formato])

        # Si el archivo existe entonces ya no se consulta a la base ni se crea
        ruta_kml = ruta_geodatos(carpeta, nombre, 'kml')

        genera_geodato_con_bloqueo(ruta_archivo, ruta_kml) do
          unless File.exist?(ruta_kml)
            self.registros = Geoportal::Snib.where(idnombrecatvalido: params[:catalogo_id], tipocoleccion: tipo_coleccion)
            to_kml
            escribe_geodato(ruta_kml, kml)
          end
          kmz(ruta_archivo.delete_suffix(".kmz"))
        end

        self.resp = { estatus: true, ruta_archivo: ruta_archivo }
      when 'mapa-app'
        self.registros = []
        
        (colecciones & tipo_coleccion).each do |col|
          self.registros << @registros_cache[:resultados][col]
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

  def tiene_registros?(reutilizar_cache: false)
    if reutilizar_cache && @registros_cache
      self.resp = { estatus: !!@registros_cache[:estatus] }
    else
      valida_registros
    end
    return unless resp[:estatus]
    return self.resp = { estatus: true } unless params[:coleccion]

    colecciones = @registros_cache[:resultados].try(:keys)
    tipo = { 'naturalista' => COLECCION_NATURALISTA, 'snib' => COLECCION_SNIB }[params[:coleccion].to_s.downcase]
    existen = tipo.present? && (Array(colecciones) & tipo).any?
    self.resp = { estatus: existen }
  end


  private

  # Evita consultas simultaneas para generar la misma entrada de cache
  def fetch_cache_region(clave)
    resultado = Rails.cache.read(clave)
    return resultado unless resultado.nil?

    directorio = Pathname.new('/tmp/enciclovida_snib_locks')
    FileUtils.mkdir_p(directorio)

    indice = Digest::SHA256.hexdigest(clave)[0, 4]
    ruta = directorio.join("#{indice}.lock")

    File.open(ruta, File::RDWR | File::CREAT, 0600) do |archivo|
      unless archivo.flock(File::LOCK_EX)
        raise IOError, 'No se pudo adquirir el bloqueo de cache SNIB'
      end

      Rails.cache.fetch(
        clave,
        expires_in: DuracionCache.parse(CONFIG.cache.busquedas_region)
      ) do
        yield
      end
    end
  end

  def consulta_especies_por_region
    resultados = Geoportal::Snib.select('idnombrecatvalido, COUNT(*) AS nregistros').group(:idnombrecatvalido).order('nregistros DESC')
    
    if campo_tipo_region.present? && params[:region_id].present?
      resultados = resultados.where(columna_region_segura.eq(params[:region_id]))
    elsif campo_tipo_region.present?  # Cuando es el conteo general por alguna division politica
      resultados = resultados.where(columna_region_segura.not_eq(nil))
    end

    conteos = resultados.pluck(
      :idnombrecatvalido,
      Arel.sql('COUNT(*) AS nregistros')
    )

    if conteos.any?
      { estatus: true, resultados: conteos.to_h }
    else
      { estatus: false, msg: 'Sin resultados en esta región' }
    end
  end  

  # Regresa todos los ejemplares de la especie seleccionada, de una forma simplificada
  def consulta_ejemplares_por_region
    resultados = Geoportal::Snib.select(:id, :latitud, :longitud, :tipocoleccion).where(idnombrecatvalido: params[:catalogo_id])

    if campo_tipo_region.present? && params[:region_id].present?
      resultados = resultados.where(columna_region_segura.eq(params[:region_id]))
    elsif campo_tipo_region.present?  # Cuando son los registros de alguna division politica en particular
      resultados = resultados.where(columna_region_segura.not_eq(nil))
    end

    filas = resultados.pluck(:id, :latitud, :longitud, :tipocoleccion)
    return { estatus: false, msg: 'Sin resultados' } if filas.empty?
    ejemplares = {}

    filas.each do |id, latitud, longitud, tipocoleccion|
      ejemplares[tipocoleccion] ||= []
      ejemplares[tipocoleccion] << [longitud, latitud, id]
    end
    
    { estatus: true, resultados: ejemplares } 
  end
  
  # Regresa la llave foranea dependiendo el tipo de region
  def columna_region_segura
    unless COLUMNAS_REGION.include?(campo_tipo_region)
      raise ArgumentError, 'Columna regional invalida'
    end

    Geoportal::Snib.arel_table[campo_tipo_region]
  end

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
    clave = "br_#{params[:catalogo_id]}__"
    @registros_cache = Rails.cache.read(clave)

    if @registros_cache.nil?
      ejemplares
      @registros_cache = Rails.cache.read(clave)
    end

    return self.resp = { estatus: false, msg: "No existe el cache: #{clave}" } if @registros_cache.nil?
    return self.resp = { estatus: false, msg: "Respuesta erronea del cache: #{clave}" } unless @registros_cache[:estatus]

    self.resp = { estatus: true }
  end

  # REVISADO: Crea o devuleve la capreta de los geodatos
  def carpeta_geodatos
    id = params[:taxon].id.to_s

    unless id.match?(/\A[1-9][0-9]*\z/)
      raise ArgumentError, 'Identificador de taxon invalido'
    end

    taxon_id = Integer(id, 10)

    public_dir = Rails.root.join('public').realpath
    base = public_dir.join('geodatos')

    asegura_directorio_geografico(base)

    carpeta = base.realpath.join(taxon_id.to_s)

    asegura_directorio_geografico(carpeta)

    unless carpeta.realpath.parent == base.realpath
      raise ArgumentError, 'Directorio fuera de geodatos'
    end

    carpeta
  end

  def asegura_directorio_geografico(ruta)
    begin
      Dir.mkdir(ruta, 0755)
    rescue Errno::EEXIST
      # El directorio puede existir por una solicitud anterior.
    end

    estado = ruta.lstat

    unless estado.directory? && !estado.symlink?
      raise ArgumentError, 'Directorio geografico invalido'
    end

    ruta
  end

  # Evita generar simultaneamente el mismo archivo geografico.
  def genera_geodato_con_bloqueo(ruta_archivo, clave)
    return if File.exist?(ruta_archivo)

    base = Rails.root.join('public', 'geodatos').realpath
    directorio = base.join('.locks')

    asegura_directorio_geografico(directorio)

    indice = Digest::SHA256.hexdigest(clave)[0, 4]
    ruta_lock = directorio.join("#{indice}.lock")

    File.open(
      ruta_lock,
      File::RDWR | File::CREAT | File::NOFOLLOW,
      0600
    ) do |archivo|
      unless archivo.stat.file?
        raise ArgumentError, 'Archivo de bloqueo invalido'
      end

      unless archivo.flock(File::LOCK_EX)
        raise IOError, 'No se pudo adquirir el bloqueo de geodatos'
      end

      yield unless File.exist?(ruta_archivo)
    end
  end

  def escribe_geodato(ruta, contenido)
    publica_geodato(ruta) do |archivo|
      archivo.puts contenido
    end
  end

  def publica_geodato(ruta)
    require 'tempfile'

    Tempfile.create(['.geodato-', '.tmp'], File.dirname(ruta)) do |archivo|
      archivo.binmode

      yield archivo

      archivo.flush
      archivo.chmod(0644)
      archivo.fsync

      begin
        File.link(archivo.path, ruta)
      rescue Errno::EEXIST
        estado = File.lstat(ruta)

        unless estado.file? && !estado.symlink?
          raise ArgumentError, 'Archivo geografico invalido'
        end
      end
    end

    ruta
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
  def texto_kml(valor)
    require 'cgi'

    texto = valor.to_s.encode(
      'UTF-8',
      invalid: :replace,
      undef: :replace,
      replace: ''
    )

    texto = texto.gsub(
      /[^\u0009\u000A\u000D\u0020-\uD7FF\uE000-\uFFFD\u{10000}-\u{10FFFF}]/,
      ''
    )

    CGI.escapeHTML(texto)
  end

  def url_kml_segura(valor, permitir_sin_esquema: false)
    require 'uri'

    url = valor.to_s.strip
    return nil if url.empty?
    return nil if url.match?(/[\x00-\x20\x7F\\]/)

    if permitir_sin_esquema && !url.match?(/\A[a-z][a-z0-9+.-]*:/i)
      return nil if url.start_with?('/')
      url = "http://#{url}"
    end

    uri = URI.parse(url)

    return nil unless uri.is_a?(URI::HTTP)
    return nil unless uri.host.present?
    return nil if uri.userinfo.present?

    uri.to_s
  rescue URI::InvalidURIError, ArgumentError
    nil
  end

  def to_kml
    nombre_cientifico = texto_kml(params[:taxon].nombre_cientifico)
    nombre_comun = texto_kml(params[:taxon].nom_com_prin(true))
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
      self.kml << "<a href=\"#{texto_kml("#{CONFIG.enciclovida_url}/especies/#{params[:taxon].id}")}\">#{nombre}</a>\n"
      self.kml << "</h4>\n"
      self.kml << "<dl>\n"

      self.kml << "<dt>Localidad</dt> <dd>#{texto_kml(registro.localidad)}</dd>\n"
      self.kml << "<dt>Municipio</dt> <dd>#{texto_kml(registro.municipiomapa)}</dd>\n"
      self.kml << "<dt>Estado</dt> <dd>#{texto_kml(registro.estadomapa)}</dd>\n"
      self.kml << "<dt>País</dt> <dd>#{texto_kml(registro.paismapa)}</dd>\n"
      self.kml << "<dt>Fecha</dt> <dd>#{texto_kml(registro.fechacolecta)}</dd>\n"
      self.kml << "<dt>Nombre del colector</dt> <dd>#{texto_kml(registro.colector)}</dd>\n"
      self.kml << "<dt>Colección</dt> <dd>#{texto_kml(registro.coleccion)}</dd>\n"
      self.kml << "<dt>Institución</dt> <dd>#{texto_kml(registro.institucion)}</dd>\n"
      self.kml << "<dt>País de la colección</dt> <dd>#{texto_kml(registro.paiscoleccion)}</dd>\n"

      url_proyecto = url_kml_segura(registro.urlproyecto)

      if registro.proyecto.present? && url_proyecto.present?
        self.kml << "<dt>Proyecto:</dt> <dd><a href=\"#{texto_kml(url_proyecto)}\">#{texto_kml(registro.proyecto)}</a></dd>\n"
      else
        self.kml << "<dt>Proyecto:</dt> <dd>#{texto_kml(registro.proyecto)}</dd>\n"
      end

      self.kml << "</dl>\n"

      url_ejemplar = url_kml_segura(registro.urlejemplar, permitir_sin_esquema: true)

      if url_ejemplar
        self.kml << "<span><text>Más información: </text><a href=\"#{texto_kml(url_ejemplar)}\">consultar</a></span>\n"
      end

      self.kml << "</div>\n"
      self.kml << "]]>\n"
      self.kml << "</description>\n"
      self.kml << '<styleUrl>#normalPlacemark</styleUrl>'
      self.kml << "<Point>\n<coordinates>\n#{texto_kml(registro.longitud)},#{texto_kml(registro.latitud)}\n</coordinates>\n</Point>\n"
      self.kml << "</Placemark>\n"
    end

    self.kml << "</Document>\n"
    self.kml << '</kml>'
  end

  # REVISADO: Comprime el kml a kmz
  def kmz(ruta)
    archivo_kml = "#{ruta}.kml"
    archivo_kmz = "#{ruta}.kmz"

    publica_geodato(archivo_kmz) do |archivo|
      File.open(archivo_kml, File::RDONLY | File::NOFOLLOW) do |origen|
        unless origen.stat.file?
          raise ArgumentError, 'Archivo KML invalido'
        end

        Zip::OutputStream.write_buffer(archivo) do |zip|
          zip.put_next_entry(File.basename(archivo_kml))

          while (bloque = origen.read(64 * 1024))
            zip.write(bloque)
          end
        end
      end
    end
  end
end
