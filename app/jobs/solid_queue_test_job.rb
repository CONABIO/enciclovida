class SolidQueueTestJob < ActiveJob::Base
  queue_as :default

  def perform(mensaje)
    Rails.logger.info "[SOLID QUEUE TEST] #{mensaje}"
  end
end
