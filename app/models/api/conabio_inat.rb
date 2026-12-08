class Api::ConabioInat < Api::Conabio

  DESCRIPCIONES = %w(conabio_plinian conabio_dgcc)

  def initialize(opc={})
    super(opc)
  end

  def nombre
    'CONABIO (Descripción para Naturalista)'
  end

  def dame_descripcion
    DESCRIPCIONES.each do |descripcion|
      desc = { 'conabio_plinian' => Api::ConabioPlinian, 'conabio_dgcc' => Api::ConabioDgcc }.fetch(descripcion)
      resp = desc.new(taxon: taxon).dame_descripcion
      return resp if resp
    end
    return nil
  end

end