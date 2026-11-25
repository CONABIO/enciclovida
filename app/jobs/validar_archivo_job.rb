class ValidarArchivoJob < ApplicationJob
  queue_as :validaciones

  def perform(tipo, atributos)
    clase = case tipo
            when "ValidacionSimple"
              ValidacionSimple
            when "ValidacionAvanzada"
              ValidacionAvanzada
            else
              raise ArgumentError, "Tipo de validacion no soportado: #{tipo}"
            end

    atributos = atributos.symbolize_keys

    validacion = clase.new
    validacion.archivo_copia = atributos.fetch(:archivo_copia)
    validacion.nombre_archivo = atributos.fetch(:nombre_archivo)
    validacion.cabecera = atributos.fetch(:cabecera)
    validacion.correo = atributos.fetch(:correo)

    unless File.file?(validacion.archivo_copia)
      raise Errno::ENOENT, validacion.archivo_copia
    end

    validacion.valida_archivo
  end
end