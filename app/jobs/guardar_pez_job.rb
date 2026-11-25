class GuardarPezJob < ApplicationJob
  queue_as :peces

  def perform(especie_id)
    pez = Pmc::Pez.find(especie_id)
    pez.save!
  end
end
