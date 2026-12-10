class EolController < ApplicationController

  # Return an HTML fragment containing checkbox inputs for EOL photos.
  # Params:
  #   taxon_id:        a taxon_id
  #   q:        a search param
  def photo_fields
    @photos = []
    @q = if !params[:q].blank?
      params[:q]
    elsif taxon_id = params[:taxon_id]
      @taxon = Especie.find_by_id(taxon_id)
      @taxon.nombre_cientifico
    end
    
    per_page = params[:limit].to_i
    per_page = 36 if per_page.blank? || per_page.to_i > 36
    page = params[:page].to_i
    page = 1 if page == 0
    offset = per_page*(page-1)+(page-1)
    limit = if offset > per_page
      75
    else
      per_page
    end

    @photos = EolPhoto.search_eol(@q, :limit => limit, :eol_page_id => params[:eol_page_id])
    @photos = @photos[offset,per_page]
    
    partial = case params[:partial].to_s
              when 'bootstrap_photo_list_form'
                'photos/bootstrap_photo_list_form'
              else
                'photos/photo_list_form'
              end

    render partial: partial, locals: {
      :photos => @photos, 
      :index => params[:index],
      :local_photos => false }
  end
    
end
