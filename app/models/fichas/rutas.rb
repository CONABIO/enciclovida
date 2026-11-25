class Fichas::Rutas < Ficha

	self.table_name = "#{CONFIG.bases.fichasespecies}.rutas"
	self.primary_key = [:especieId,  :categoriaruta]
end
