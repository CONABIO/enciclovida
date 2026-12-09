class NombreRegion < ActiveRecord::Base

  self.table_name = "#{CONFIG.bases.cat}.RelNomNomComunRegion"
  self.primary_key = [:IdNomComun, :IdNombre, :IdRegion]

  alias_attribute :nombre_comun_id, :IdNomComun
  alias_attribute :especie_id, :IdNombre
  alias_attribute :region_id, :IdRegion
  alias_attribute :observaciones, :Observaciones

  attr_accessor :nombre_comun_id_falso

  belongs_to :region, foreign_key: :IdRegion, primary_key: :IdRegion

  belongs_to :especie, foreign_key: 'IdNombre', primary_key: 'IdNombre'
  belongs_to :nombre_comun, foreign_key: 'IdNomComun', primary_key: 'IdNomComun'

  belongs_to :bibliografia, foreign_key: NombreComun.attribute_alias(:id)

end
