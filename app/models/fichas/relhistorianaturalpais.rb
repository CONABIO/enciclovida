class Fichas::Relhistorianaturalpais < Ficha

	self.table_name = "#{CONFIG.bases.fichasespecies}.relhistorianaturalpais"
	self.primary_key = [:historiaNaturalId,  :paisId]
	belongs_to :historiaNatural, :class_name => 'Fichas::Historianatural', :foreign_key => 'historiaNaturalId'

end
