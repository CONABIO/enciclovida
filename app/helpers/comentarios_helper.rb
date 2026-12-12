module ComentariosHelper
  include EspeciesHelper

  ETIQUETAS_COMENTARIO = %w[
    a b strong i em u s strike del
    br p div span font
    ul ol li
    table thead tbody tfoot tr td th
    blockquote pre code hr img
    h1 h2 h3 h4 h5 h6
  ].freeze

  ATRIBUTOS_COMENTARIO = %w[
    href src alt title
    class style
    width height
    colspan rowspan
    align valign
    color face size
    border cellpadding cellspacing
    lang dir bgcolor clear
  ].freeze

  # Protege el HTML de los comentarios sin modificar su almacenamiento.
  def comentario_html_seguro(contenido)
    sanitize(
      contenido.to_s.gsub("\n", "<br />"),
      tags: ETIQUETAS_COMENTARIO,
      attributes: ATRIBUTOS_COMENTARIO
    )
  end
end
