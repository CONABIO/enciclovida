class EspecieRegion < ActiveRecord::Base

  self.table_name = "#{CONFIG.bases.cat}.RelNombreRegion"
  self.primary_key = [:IdNombre, :IdRegion, :IdTipoDistribucion]
  # Los alias con las tablas de catalogos
  alias_attribute :especie_id, :IdNombre
  alias_attribute :region_id, :IdRegion
  alias_attribute :tipo_distribucion_id, :IdTipoDistribucion
  alias_attribute :observaciones, :Observaciones

  attr_accessor :region_id_falso
  validates_presence_of :especie_id, :region_id

  belongs_to :region, :foreign_key => Region.attribute_alias(:id)
  belongs_to :especie, foreign_key: :IdNombre, primary_key: :IdNombre
  belongs_to :tipo_distribucion, -> {
    if I18n.locale.present?
      I18n.locale.to_s == 'es-cientifico' ? distribuciones_vista_especialistas : distribuciones_vista_general
    else
      all
    end
  }, foreign_key: TipoDistribucion.attribute_alias(:id)
  has_many :nombres_regiones,
           class_name: 'NombreRegion',
           primary_key: [:IdNombre, :IdRegion],
           foreign_key: [:IdNombre, :IdRegion]

end
