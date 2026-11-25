class Fichas::Conservacion < Ficha

	self.table_name = "#{CONFIG.bases.fichasespecies}.conservacion"
	self.primary_key = [:conservacionId,  :especieId]
	belongs_to :cat_gruposEspecies, :class_name => 'Fichas::Cat_Gruposespecies', :foreign_key => 'Id'
	belongs_to :taxon, :class_name => 'Fichas::Taxon', :foreign_key => 'especieId'

end
