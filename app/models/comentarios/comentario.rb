class Comentario < ActiveRecord::Base

  self.table_name = "#{CONFIG.bases.ev}.comentarios"
  self.primary_key = 'id'

  belongs_to :especie
  belongs_to :usuario, optional: true
  belongs_to :usuario2, :class_name => 'Usuario', :foreign_key => 'usuario_id2', optional: true
  belongs_to :categorias_contenido, :class_name => 'CategoriasContenido', :foreign_key => 'categorias_contenido_id'

  has_ancestry

  scope :ordered_by_ancestry, -> {
    columna = arel_table[ancestry_column]

    prioridad = Arel::Nodes::Case.new
      .when(columna.eq(nil)).then(0)
      .else(1)

    reorder(prioridad.asc, columna.asc)
  }

  scope :ordered_by_ancestry_and, ->(orden) {
    direccion = orden.to_s.upcase

    raise ArgumentError, 'Orden inválido' unless %w[ASC DESC].include?(direccion)

    columna = arel_table[ancestry_column]
    identificador = arel_table[primary_key]

    prioridad = Arel::Nodes::Case.new
      .when(columna.eq(nil)).then(0)
      .else(1)

    orden_id = direccion == 'ASC' ? identificador.asc : identificador.desc

    reorder(prioridad.asc, columna.asc, orden_id)
  }

  has_one :general, :class_name => 'ComentarioGeneral', :foreign_key => 'comentario_id'
  has_one :comentario_proveedor, :class_name => 'ComentarioProveedor', :foreign_key => 'comentario_id'

  attr_accessor :cuantos, :con_verificacion, :es_admin, :es_respuesta, :es_propietario

  validates_presence_of :comentario
  validates_presence_of :especie_id
  validates_presence_of :categorias_contenido_id
  validates_presence_of :nombre, :if => :inicio_sesion?
  validates_format_of :correo, :with => Usuario::CORREO_REGEX, :message => Usuario::CORREO_INVALIDO_MSG, :if => :inicio_sesion?
  validates_length_of :correo, :within => 6..100, :if => :inicio_sesion?

  after_create :idABase32

  # Este scope de usuarios2 se queda porque hago dos joins a la misma tabla y necesito diferenciar los campos
  scope :join_usuarios2,-> { joins('LEFT JOIN usuarios u2 ON u2.id=comentarios.usuario_id2') }
  scope :select_basico, -> {
    comentarios = arel_table
    usuarios = Usuario.arel_table
    especies = Especie.arel_table
    adicionales = Adicional.arel_table
    usuario2 = usuarios.alias('u2')

    espacio = Arel::Nodes.build_quoted(' ')

    nombre_usuario = Arel::Nodes::NamedFunction.new(
      'CONCAT',
      [usuarios[:nombre], espacio, usuarios[:apellido]]
    )

    nombre_usuario2 = Arel::Nodes::NamedFunction.new(
      'CONCAT',
      [usuario2[:nombre], espacio, usuario2[:apellido]]
    )

    select(
      comentarios[:id],
      comentarios[:comentario],
      comentarios[:correo],
      comentarios[:nombre].as('c_nombre'),
      comentarios[:usuario_id],
      comentarios[:usuario_id2],
      comentarios[:especie_id],
      comentarios[:ancestry],
      comentarios[:created_at],
      comentarios[:updated_at],
      comentarios[:estatus],
      comentarios[:fecha_estatus],
      comentarios[:categorias_contenido_id],
      comentarios[:institucion].as('c_institucion'),
      nombre_usuario.as('u_nombre'),
      usuarios[:email].as('u_email'),
      usuarios[:institucion].as('u_institucion'),
      especies[Especie.attribute_alias(:nombre_cientifico)].as('nombre_cientifico'),
      adicionales[:nombre_comun_principal],
      adicionales[:foto_principal],
      nombre_usuario2.as('u2_nombre'),
      especies[Especie.attribute_alias(:ancestry_ascendente_directo)].as('ancestry_ascendente_directo')
    )
  }

  scope :datos_basicos,-> { select_basico.left_joins(:usuario, :especie => :adicional).join_usuarios2 }


  POR_PAGINA_PREDETERMINADO = 10
  RESUELTOS = [3,4] # Casos de comentarios marcados como resueltos
  RESPUESTA = 6 # Es una respuesta a un comentario
  OCULTAR = 5  # Nunca se borran comentarios, a lo mas los ocualtamos de la vista
  MODERADOR = 1  # Significa que esta pendiente de mostrarse en la ficha

  # REVISADO: Verifica no validar nombre si ya inicio sesion
  def inicio_sesion? 
    usuario_id.blank?
  end

  # REVISADO: Opciones para los estatus
  def self.options_for_select
    [['No público y pendiente',1],['Público y pendiente',2],['Público y resuelto',3],['No público y resuelto',4],['Eliminar',5]]
  end

  # REVISADO: Conviete a base 32 los ids de los comentarios para evitar que el numero sea muy grande
  def idABase32
    Comentario.transaction do
      idBase32 = Comentario.where(:id => '', :created_at => self.created_at.to_time, :comentario => self.comentario)[0].idConsecutivo.to_s(32)
      update_column(:id, idBase32)
      ComentarioGeneral.new(comentario_id: idBase32, subject: '', commentArray: [].to_json).save if categorias_contenido_id == CategoriasContenido::COMENTARIO_ENCICLOVIDA
    end
  end

  # Completa el nombre, correo y de quien es el comentario (OP o respuesta)
  def completa_info(root_usuario_id=nil)

      effective_usuario_id = (usuario_id.present? && usuario_id > 0) ? usuario_id : nil

    if effective_usuario_id.present?
      self.es_propietario = root_usuario_id == self.usuario_id

      begin
        # Usar read_attribute para acceder a valores de consultas con alias
        self.nombre = read_attribute(:u_nombre) || "#{usuario.nombre} #{usuario.apellido}".strip
        self.correo = read_attribute(:u_email) || usuario.email
        self.institucion = read_attribute(:u_institucion) || usuario.institucion
      rescue
        u = usuario
        self.nombre = "#{u.nombre} #{u.apellido}".strip
        self.correo = u.email
        self.institucion = u.institucion
      end

    else
      begin
        # Acceder al alias c_nombre usando read_attribute
        self.nombre = read_attribute(:c_nombre) || self.nombre
        self.institucion = read_attribute(:c_institucion) || self.institucion
        self.es_propietario = true
      rescue
        self.es_propietario = true
      end
    end
  end
end
