module AncestryCompatibility
  extend ActiveSupport::Concern

  included do
    scope :ordered_by_ancestry, -> {
      columna = arel_table[ancestry_column]

      prioridad = Arel::Nodes::Case.new
        .when(columna.eq(nil)).then(0)
        .else(1)

      reorder(prioridad.asc, columna.asc)
    }

    scope :ordered_by_ancestry_and, ->(orden) {
      ordered_by_ancestry.order(orden)
    }
  end
end
