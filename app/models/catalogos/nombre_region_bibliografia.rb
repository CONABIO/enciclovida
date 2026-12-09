class NombreRegionBibliografia < ActiveRecord::Base

  self.table_name = "#{CONFIG.bases.cat}.RelNomNomComunRegionBiblio"
  self.primary_key = [:IdNomComun, :IdNombre, :IdRegion, :IdBibliografia]
  attr_accessor :bibliografia_id_falsa
  belongs_to :especie, foreign_key: :IdNombre, primary_key: :IdNombre
  belongs_to :region, foreign_key: :IdRegion, primary_key: :IdRegion
  belongs_to :bibliografia, :foreign_key => Bibliografia.attribute_alias(:id)
  belongs_to :nombre_comun, foreign_key: :IdNomComun, primary_key: :IdNomComun

end
