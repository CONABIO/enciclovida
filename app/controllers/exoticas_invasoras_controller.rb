class ExoticasInvasorasController < ApplicationController

  POR_PAGINA = 30

  def index
    @pagina = [params[:pagina].to_i, 1].max

    @catalogos = ExoticaCatalogo.activos
                                .where.not(tipo: "tipo_documento")
                                .group_by(&:tipo)

    @exoticas = ExoticaInvasora
      .joins(:especie)
      .includes(:catalogos, :documentos, especie: :adicional)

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

    @exoticas.each do |exotica|
      exotica.especie.asigna_categorias
    end
  end

  def exportar
    @catalogos = ExoticaCatalogo.activos.where.not(tipo: "tipo_documento").group_by(&:tipo)
    @exoticas = ExoticaInvasora.joins(:especie).includes(:catalogos, :documentos, especie: :adicional )
    if params[:especie_id].present?
      aplicar_busqueda
    else
      aplicar_filtros_catalogos
    end
    @exoticas = @exoticas.distinct.order(created_at: :desc)
    @exoticas.each { |exotica| exotica.especie.asigna_categorias }
    respond_to do |format|
      format.xlsx
    end
  end

  private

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