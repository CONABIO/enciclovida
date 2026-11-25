class ExportarListaJob < ApplicationJob
  queue_as :descargar_taxa

  def perform(lista_id, formato, opciones = {})
    lista = Lista.find(lista_id)

    opciones = opciones.deep_symbolize_keys

    case formato.to_s
    when "xlsx"
      lista.to_excel(opciones)
    when "pdf"
      lista.to_pdf(opciones)
    else
      raise ArgumentError, "Formato no soportado: #{formato}"
    end
  end
end