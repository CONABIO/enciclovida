class NombreComun < ActiveRecord::Base

  self.table_name = "#{CONFIG.bases.cat}.NomComun"
  self.primary_key = 'IdNomComun'

  # Los alias con las tablas de catalogos
  alias_attribute :id, :IdNomComun
  alias_attribute :nombre_comun, :NomComun
  alias_attribute :observaciones, :Observaciones
  alias_attribute :lengua, :Lengua

  has_many :nombres_regiones_bibliografias, :class_name => 'NombreRegionBibliografia', :dependent => :destroy, :foreign_key => attribute_alias(:id)
  has_many :bibliografias, :through => :nombres_regiones_bibliografias, :source => :bibliografia

  has_many :nombres_regiones, class_name: 'NombreRegion', foreign_key: 'IdNomComun', primary_key: 'IdNomComun'
  has_many :especies, through: :nombres_regiones, source: :especie

  # El orden de las lenguas, ya para que no se enojen!!!
  LENGUAS_PRIMERO = ['Español', 'Español México', 'Náhuatl', 'Maya', 'Otomí', 'Huasteco', 'Purépecha', 'Huichol', 'Zapoteco', 'Totonaco', 'Mixteco', 'Mazahua', 'Tepehuano', 'Inglés']
  LENGUAS_ULTIMO = ['Bavarian', 'Aymara', 'Afrikáans', 'Romansh', 'Sardinian', 'Rumano', 'Friulian', 'Ladino', 'Estonio', 'Albanés', 'Zaza', 'Hindi', 'Búlgaro', 'Ruso', 'Japonés', 'Hebreo', 'Coreano', 'Vermont Flora Codes', 'ND']
  LENGUAS_PROHIBIDAS = ['Chino']  # Truena la condificaion, incluso cambiandola a utf8mb4

  def species_or_lower?(cat, con_genero = false)
    if con_genero
      Especie::SPECIES_OR_LOWER.include?(cat) || Especie::BAJO_GENERO.include?(cat)
    else
      Especie::SPECIES_OR_LOWER.include?(cat)
    end
  end

end
