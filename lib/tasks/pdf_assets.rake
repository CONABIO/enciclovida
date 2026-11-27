namespace :pdf do
  desc "Compila las fuentes de iconos necesarias para los PDF"
  task assets: :environment do
    fuentes = %w(
      enciclovida_font_icons.ttf
      enciclovida_font_icons.eot
      enciclovida_font_icons.svg
      enciclovida_font_icons.woff
      enciclovida_font_icons.woff2
    )

    assets = Rails.application.assets

    abort "Sprockets no está disponible" unless assets

    destino = Rails.root.join("public", "assets")

    FileUtils.mkdir_p(destino)

    fuentes.each do |nombre|
      asset = assets.find_asset(nombre)

      abort "No se encontró la fuente: #{nombre}" unless asset

      archivo = destino.join(asset.digest_path)

      if File.file?(archivo) && File.size(archivo) == asset.bytesize
        puts "[OK] #{nombre} ya disponible"
      else
        asset.write_to(archivo)
        puts "[GENERADO] #{asset.digest_path}"
      end
    end

    puts "Fuentes PDF disponibles correctamente"
  end
end
