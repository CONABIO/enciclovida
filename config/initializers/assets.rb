Rails.application.config.assets.precompile += %w(
inicio/inicio.js soulmate.css descripcion_app.css
busquedas/avanzada/avanzada.js lib/scrolling.js busquedas/avanzada/basica.js busquedas/region/descargas.js
especies/especies.js especies/fichas/fichas_extra.js especies/media/bdi.js especies/media/multimedia.js especies/comentarios/comentarios_extra.js
busquedas.css carrusel.css especies/obligatorios.js
busquedas/clasificacion/por_clasificacion.css busquedas/clasificacion/por_clasificacion_extra.js
busquedas/region/por_region.js busquedas/region/por_region_extra.js busquedas/region/por_region.css
peces/peces.js peces/propiedades_extra.js peces/peces.css peces/propiedades_extra.css
especies/mapa/mapa.js especies/mapa/mapa_delayed.js especies/mapa/mapa.css
comentarios/comentarios.js
metamares/metamares.js metamares/graficas.js
fichas/fichas.js especies/fichas.scss estadisticas/estadisticas.js estadisticas/estadisticas.css
application_b3.js boots3-downgrade/application_b3.scss
busquedas/avanzada/avanzada.scss
inicio.scss especies/especies.scss
admin/admin.js admin/catalogos/catalogos_extra.js
lib/bootstrap-select.min.css lib/bootstrap-select.min.js
busquedas/region/por_region.scss metamares/metamares.css metamares/metamares_b4.css metamares/graficas.css
jquery-ui.js
busquedas/busquedas.css busquedas/avanzada/checklist.css
application_guias.scss)
Rails.application.config.assets.precompile.reject! do |asset|
  asset.is_a?(Regexp) &&
    asset.source == '\.(?:svg|eot|woff|woff2|ttf)$'
end
# Hoja de estilos requerida por las guias PDF
Rails.application.config.assets.precompile += %w[
  busquedas/region/especies.pdf.css
]
