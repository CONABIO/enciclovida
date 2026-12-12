class Admin::Region < Region

  scope :autocompleta, ->(termino) { select(:id, :nombre_region, :tipo_region_id).includes(:tipo_region).where("CONVERT(NombreRegion USING utf8mb4) COLLATE utf8mb4_general_ci LIKE ?", "%#{termino}%").limit(10) }

end
