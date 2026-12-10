class WikimediaCommonsController < ApplicationController

  # Return an HTML fragment containing checkbox inputs for Wikimedia Commons photos.
  # Params:
  #   taxon_id:        a taxon_id
  #   q:        a search param
  def photo_fields
    @photos = []
    taxon_id = params[:taxon_id]
    @taxon = Especie.find_by_id(taxon_id)
    name = params[:q].blank? ? @taxon.try(:nombre_cientifico) : params[:q]
    
    @photos = WikimediaCommonsPhoto.search_wikimedia_for_taxon(name, 
      :page => params[:page], 
      :per_page => params[:per_page], 
      :limit => params[:limit]
    ) || []
    @photos = @photos.compact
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
