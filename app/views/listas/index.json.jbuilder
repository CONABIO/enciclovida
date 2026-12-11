json.array! @listas do |lista|
  json.extract! lista,
                :id,
                :nombre_lista,
                :columnas,
                :created_at,
                :updated_at

  json.url lista_url(lista, format: :json)
end
