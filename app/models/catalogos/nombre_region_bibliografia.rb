class NombreRegionBibliografia < ActiveRecord::Base

  self.table_name = "#{CONFIG.bases.cat}.RelNomNomComunRegionBiblio"
  self.primary_key = [:IdNomComun, :IdNombre, :IdRegion, :IdBibliografia]
  alias_attribute :especie_id, :IdNombre
  alias_attribute :region_id, :IdRegion
  alias_attribute :nombre_comun_id, :IdNomComun
  alias_attribute :bibliografia_id, :IdBibliografia
  alias_attribute :observaciones, :Observaciones

  attr_accessor :bibliografia_id_falsa
  belongs_to :especie, foreign_key: :IdNombre, primary_key: :IdNombre, inverse_of: :nombres_regiones_bibliografias
  belongs_to :region, foreign_key: :IdRegion, primary_key: :IdRegion
  belongs_to :bibliografia, :foreign_key => Bibliografia.attribute_alias(:id)
  belongs_to :nombre_comun, foreign_key: :IdNomComun, primary_key: :IdNomComun

end
