class ExoticasInvasorasController < ApplicationController

  POR_PAGINA = 30

  def index
    @pagina = [params[:pagina].to_i, 1].max

    @catalogos = ExoticaCatalogo.activos
                                .where.not(tipo: "tipo_documento")
                                .group_by(&:tipo)

    @exoticas = ExoticaInvasora
      .joins(:especie)
      .includes(:catalogos, documentos: :tipo_documento, especie: :adicional)

    if params[:especie_id].present?
      aplicar_busqueda
    else
      aplicar_filtros_catalogos
    end

    # Orden alfabético por nombre científico
    @exoticas = @exoticas.distinct.reorder(
      Arel.sql(
        '`Nombre`.`NombreCompleto` ASC, `exoticas_invasoras`.`id` ASC'
      )
    )

    # Total de registros
    @totales = @exoticas.except(:order).count

    # Paginación
    @paginas = (@totales.to_f / POR_PAGINA).ceil

    @pagina = @paginas if @paginas > 0 && @pagina > @paginas

    @exoticas = @exoticas
      .limit(POR_PAGINA)
      .offset((@pagina - 1) * POR_PAGINA)

    preparar_datos_publicos
  end

  def exportar
    @catalogos = ExoticaCatalogo.activos.where.not(tipo: "tipo_documento").group_by(&:tipo)
    @exoticas = ExoticaInvasora.joins(:especie).includes(:catalogos, documentos: :tipo_documento, especie: :adicional)
    if params[:especie_id].present?
      aplicar_busqueda
    else
      aplicar_filtros_catalogos
    end
    @exoticas = @exoticas.distinct.order(created_at: :desc)
    preparar_datos_publicos
    respond_to do |format|
      format.xlsx
    end
  end

  private

  # Prepara los datos del listado y del Excel sin consultas N+1.
  def preparar_datos_publicos
    @exoticas.load

    especies = @exoticas.map(&:especie).uniq(&:id)
    rutas = especies.to_h { |especie| [especie.id, especie.path_ids] }

    ids_familia = CategoriaTaxonomica.all.select do |categoria|
      I18n.transliterate(categoria.nombre_categoria_taxonomica)
          .gsub(' ', '_').downcase == 'familia'
    end.map(&:id)

    familias = {}

    rutas.values.flatten.uniq.each_slice(1000) do |ids|
      Especie.where(id: ids, categoria_taxonomica_id: ids_familia)
             .pluck(:id, :nombre).each do |id, nombre|
        familias[id] = nombre
      end
    end

    especies.each do |especie|
      ids = rutas.fetch(especie.id).uniq.select { |id| familias.key?(id) }

      if ids.size > 1
        # Conserva el comportamiento original en casos ambiguos.
        especie.asigna_categorias
      else
        especie.x_familia = familias[ids.first]
      end
    end

    @catalogos_por_exotica = @exoticas.to_h do |exotica|
      [exotica.id, exotica.catalogos.sort_by(&:id).group_by(&:tipo)]
    end
  end

  def aplicar_busqueda
    return if params[:especie_id].blank?

    @exoticas = @exoticas.where(
      especie_id: params[:especie_id]
    )
  end

  def aplicar_filtros_catalogos
  @catalogos.each_key.with_index do |tipo, index|
    catalogo_id = params["#{tipo}_id"]
    next if catalogo_id.blank?
    alias_eic = "eic_filtro_#{index}"
    alias_ec = "ec_filtro_#{index}"
    exoticas = ExoticaInvasora.arel_table

    eic = Arel::Table.new("exoticas_invasoras_catalogos").alias(alias_eic)
    ec = Arel::Table.new("exoticas_catalogos").alias(alias_ec)

    joins = exoticas.join(eic).
      on(eic[:exotica_invasora_id].eq(exoticas[:id])).
      join(ec).
      on(ec[:id].eq(eic[:catalogo_id])).
      join_sources

    @exoticas = @exoticas.joins(joins).
      where(ec[:tipo].eq(tipo)).
      where(ec[:id].eq(catalogo_id))
  end
end

end