class ExportarListaJob < ApplicationJob
  queue_as :descargar_taxa
  self.log_arguments = false

  def perform(lista_id, formato, opciones = {})
    lista = Lista.find(lista_id)
    opciones = opciones.deep_symbolize_keys

    if opciones[:region] && opciones[:hash_especies].is_a?(Hash)
      opciones[:hash_especies] =
        opciones[:hash_especies].stringify_keys
    end

    resultado = case formato.to_s
                when "xlsx"
                  lista.to_excel(opciones)
                when "pdf"
                  lista.to_pdf(opciones)
                else
                  raise ArgumentError,
                        "Formato no soportado: #{formato}"
                end

    unless resultado.is_a?(Hash) && resultado[:estatus] == true
      mensaje = resultado.is_a?(Hash) ? resultado[:msg] : nil

      raise StandardError,
            mensaje.presence || "Error al exportar lista #{lista_id}"
    end

    resultado
  end
end
