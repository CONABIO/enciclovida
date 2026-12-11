class Admin::Catalogo < Catalogo

  attr_accessor :ajax, :especie_id, :catalogo_id, :nombre_cientifico

  has_many :especies_catalogo, class_name: 'Admin::EspecieCatalogo', foreign_key: attribute_alias(:id), inverse_of: :catalogo
  has_many :especies, -> { order(:nombre_cientifico) }, through: :especies_catalogo, source: :especie

  before_save :verifica_niveles

  scope :select_concat_niveles, -> {
    niveles = (1..5).map do |nivel|
      Arel::Nodes::NamedFunction.new(
        'LPAD',
        [
          arel_table["Nivel#{nivel}"],
          Arel::Nodes.build_quoted(2),
          Arel::Nodes.build_quoted('*')
        ]
      )
    end

    concatenacion = Arel::Nodes::NamedFunction.new('CONCAT', niveles)

    select(:id, :descripcion, :nivel1, :nivel2, :nivel3, :nivel4, :nivel5)
      .select(concatenacion.as('niveles'))
  }
  scope :select_index, -> {
    columna = Admin::EspecieCatalogo.arel_table[
      Admin::EspecieCatalogo.attribute_alias(:especie_id)
    ]

    select(columna.count.as('totales')).select_concat_niveles
  }
  scope :usos, -> { where(nivel1: 11) }
  scope :catalogos_ordenados, -> { select(:id, :descripcion).select_concat_niveles.usos.order("niveles ASC") }

  # Para hacer el query con o sin filtros
  def query_index
    query = Admin::Catalogo.select_index.left_joins(:especies_catalogo).group(Admin::Catalogo.arel_table[:IdCatNombre]).order(Arel.sql('niveles ASC'), Admin::Catalogo.arel_table[:Descripcion].asc)

    query = query.where(nivel1: nivel1) if nivel1.present?

    if especie_id.present?
      begin
        self.nombre_cientifico = Especie.find(especie_id).nombre_cientifico
      end

      query = query.where(Admin::EspecieCatalogo.arel_table[Admin::EspecieCatalogo.attribute_alias(:especie_id)].eq(especie_id))
    end

    query
  end

  def dame_nivel1
    Admin::Catalogo.where(nivel2: 0, nivel3: 0, nivel4: 0, nivel5: 0).where(Admin::Catalogo.arel_table[:Nivel1].gt(0)).order(:descripcion).map{ |c| [c.descripcion, c.nivel1] }
  end

  def dame_nivel2
    return [] unless (nivel2.present? || ajax.present?)
    Admin::Catalogo.where(nivel1: nivel1, nivel3: 0, nivel4: 0, nivel5: 0).where(Admin::Catalogo.arel_table[:Nivel2].gt(0)).order(:descripcion).map{ |c| [c.descripcion, c.nivel2] }
  end

  def dame_nivel3
    return [] unless (nivel3.present? || ajax.present?)
    Admin::Catalogo.where(nivel1: nivel1, nivel2: nivel2, nivel4: 0, nivel5: 0).where(Admin::Catalogo.arel_table[:Nivel3].gt(0)).order(:descripcion).map{ |c| [c.descripcion, c.nivel3] }
  end

  def dame_nivel4
    return [] unless (nivel4.present? || ajax.present?)
    Admin::Catalogo.where(nivel1: nivel1, nivel2: nivel2, nivel3: nivel3, nivel5: 0).where(Admin::Catalogo.arel_table[:Nivel4].gt(0)).order(:descripcion).map{ |c| [c.descripcion, c.nivel4] }
  end

  def dame_nivel5
    return [] unless (nivel5.present? || ajax.present?)
    Admin::Catalogo.where(nivel1: nivel1, nivel2: nivel2, nivel3: nivel3, nivel4: nivel4).where(Admin::Catalogo.arel_table[:Nivel5].gt(0)).order(:descripcion).map{ |c| [c.descripcion, c.nivel5] }
  end

  def self.dame_todos_ordenados
    catalogos = []

    self.catalogos_ordenados.each do |catalogo|
      index_catalogos = -1

      if catalogo.nivel2 == 0  # Catalogo principal
        index_catalogos+= 1
        catalogos[index_catalogos] = [catalogo.descripcion, []]
      else  # Se añaden a la cateoria principal en cuestion y a la posicion de las opciones
        guiones = '-'*(catalogo.nivel3 + catalogo.nivel4 + catalogo.nivel5)
        catalogos[index_catalogos][1] << [guiones << catalogo.descripcion, catalogo.id]
      end  
    end

    catalogos
  end

  accepts_nested_attributes_for :especies_catalogo, reject_if: :all_blank, allow_destroy: true


  private

  def verifica_niveles
    self.nivel1 = 0 unless nivel1.present?
    self.nivel2 = 0 unless nivel2.present?
    self.nivel3 = 0 unless nivel3.present?
    self.nivel4 = 0 unless nivel4.present?
    self.nivel5 = 0 unless nivel5.present?
  end

end
