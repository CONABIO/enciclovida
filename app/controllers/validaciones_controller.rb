require "securerandom"

class ValidacionesController < ApplicationController

  before_action :tipo_validacion, only: [:simple, :avanzada]
  layout Proc.new{['update', 'insert', 'delete'].include?(action_name) ? false : 'application'}
  
  # Vista de la validacion simple y avanzada
  def index
  end

  # Es una validacion solo con el nombre cientifico, ya sea por medio de una lista o archivo
  def simple
    @errores = []

    if params[:lista].present?  # Valida por una lista de nombres cientificos al vuelo
      validacion = ValidacionSimple.new
      validacion.lista = params[:lista]
      resp = validacion.valida_lista

      if resp[:estatus]
        @coincidencias = validacion.recurso_validado
        resp = validacion.guarda_excel

        if resp[:estatus]
          @excel_url = resp[:excel_url]  # Guarda el excel para poder consumirlo en la respuesta, a lo mas 200
        end

      else
        @errores << resp[:msg]
      end

    else  # entonces trata de validar por archivo
      if @modelo[:estatus]
        resp = valida_archivo(@modelo[:tipo_validacion])

        if resp[:estatus]
          @subio_excel = resp[:estatus]
        else
          @errores << resp[:msg]
        end
      else
        @errores << @modelo[:msg]
      end  # End @modelo

    end  # End lista.present?
  end

  # Validacion a traves de un excel .xlsx y que conlleva mas columnas a validar
  def avanzada
    @errores = []

    if @modelo[:estatus]
      resp = valida_archivo(@modelo[:tipo_validacion])

      if resp[:estatus]
        @subio_excel = resp[:estatus]
      else
        @errores << resp[:msg]
      end
    else
      @errores << @modelo[:msg]
    end  # End @modelo
  end

  # Regresa una especie si es que coincidio 100% con el nombre científico
  def encuentra_por_nombre
    validacion = Validacion.new
    validacion.nombre_cientifico = params[:nombre]
    validacion.encuentra_por_nombre

    respond_to do |format|
      format.json do
        render json: validacion.validacion
      end
    end
  end


  private

  def crea_copia_archivo
    archivo = params[:archivo]

    ruta_archivo = Rails.root.join(
      'storage',
      'validaciones',
      Time.current.strftime('%Y%m%d')
    )

    FileUtils.mkdir_p(ruta_archivo, mode: 0700)

    archivo_copia = ruta_archivo.join(
      "#{SecureRandom.uuid}.xlsx"
    )

    File.open(
      archivo_copia,
      File::WRONLY | File::CREAT | File::EXCL,
      0600
    ) do |destino|
      archivo.tempfile.rewind
      IO.copy_stream(archivo.tempfile, destino)
    end

    { estatus: true, archivo_copia: archivo_copia.to_s }
  rescue SystemCallError, IOError => e
    Rails.logger.error(
      "Error al almacenar archivo de validacion: #{e.class}"
    )

    {
      estatus: false,
      msg: 'No fue posible almacenar el archivo'
    }
  end

  def comprueba_columnas(cabecera, validacion)
    columnas = validacion::COLUMNAS_OPCIONALES.merge(validacion::COLUMNAS_OBLIGATORIAS)
    columnas_obligatoraias = validacion::COLUMNAS_OBLIGATORIAS.keys.map{|c| c.to_s}
    columnas_asociadas = Hash.new

    cabecera.each do |c|
      next unless c.present?  # para las columnas que son cabeceras y estan vacias
      cab = I18n.transliterate(c).gsub(' ','_').gsub('-','_').downcase.strip
      col_coincidio = columnas.map{ |k,v| v.include?(cab) ? k : nil }
      columnas_asociadas[col_coincidio.compact.first.to_s] = c if col_coincidio.compact.count == 1
    end

    faltantes = columnas_obligatoraias - columnas_asociadas.keys
    columnas_faltantes = faltantes.map{|cf| t("columnas_obligatorias_excel.#{cf}")}

    {faltan: columnas_faltantes, asociacion: columnas_asociadas}
  end

  def valida_archivo(validacion)
    return {estatus: false,  msg: 'No se subió ningún archivo o lista, por favor verifica'} unless params[:archivo].present?
    return {estatus: false, msg: "La extension \"#{params[:archivo].content_type}\" no esta permitida, las validas son: #{Validacion::FORMATOS_PERMITIDOS.join(', ')}"} unless Validacion::FORMATOS_PERMITIDOS.include?(params[:archivo].content_type)
    return {estatus: false, msg: 'No fue anotado ningún correo para la validación o se inicio sesión'} if params[:correo].blank? && !usuario_signed_in?
    limite_mb = Integer(ENV.fetch('VALIDACIONES_MAX_MB', '50'))

    if params[:archivo].size > limite_mb.megabytes
      return {
        estatus: false,
        msg: "El archivo supera el limite de #{limite_mb} MB"
      }
    end

    if params[:archivo].size.zero?
      return {
        estatus: false,
        msg: 'El archivo esta vacio'
      }
    end

    copia = crea_copia_archivo
    return {estatus: false, msg: copia[:msg]} unless copia[:estatus]

    # Por si no cumple con las columnas obligatorias
    xlsx = Roo::Excelx.new(copia[:archivo_copia])
    sheet = xlsx.sheet(0)  # toma la primera hoja por default
    cabecera = sheet.row(1)
    cc = comprueba_columnas(cabecera, validacion)
    return {estatus: false, msg: "Algunas columnas obligatorias no fueron encontradas en tu excel: #{cc[:faltan].join(', ')}"} if cc[:faltan].any?

    # Asigna unas variables
    validacion = validacion.new
    validacion.archivo_copia = copia[:archivo_copia]
    validacion.nombre_archivo = params[:archivo].original_filename
    validacion.cabecera = cc[:asociacion]

    # Para asignar el correo
    if usuario_signed_in?
      validacion.correo = current_usuario.email
    else
      if Usuario::CORREO_REGEX.match(params[:correo])
        validacion.correo = params[:correo]
      else
        return {estatus: false, msg:'El correo que proporcionaste no es válido, por favor verifica.'}
      end
    end

    if Rails.env.production?
      ValidarArchivoJob.perform_later(validacion.class.name, {
          archivo_copia: validacion.archivo_copia,
          nombre_archivo: validacion.nombre_archivo,
          cabecera: validacion.cabecera,
          correo: validacion.correo
        }
      )
    else
      validacion.valida_archivo
    end

    {estatus: true}
  end

  def tipo_validacion
    tipo = case action_name
           when 'simple'
             ValidacionSimple
           when 'avanzada'
             ValidacionAvanzada
           end

    @modelo = if tipo
                { estatus: true, tipo_validacion: tipo }
              else
                {
                  estatus: false,
                  msg: 'Lo sentimos, ocurrio un error en la acción que consultaste.'
                }
              end
  end

end
