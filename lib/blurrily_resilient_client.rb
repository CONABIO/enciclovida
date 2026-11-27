require 'blurrily/client'
require 'thread'

class BlurrilyResilientClient < Blurrily::Client

  CONNECTION_ERRORS = [
    Errno::EPIPE,
    Errno::ECONNRESET,
    Errno::ECONNREFUSED,
    Errno::ECONNABORTED,
    Errno::ETIMEDOUT,
    IOError,
    EOFError,
    SocketError
  ].freeze

  def initialize(options = {})
    super(options)
    @mutex = Mutex.new
  end

  private

  def send_cmd_and_get_results(argv)
    @mutex.synchronize do
      intentos = 0

      begin
        super(argv)

      rescue *CONNECTION_ERRORS => e
        desconectar

        if argv.first == 'FIND' && intentos.zero?
          intentos += 1
          registrar_reconexion(e)
          retry
        end

        raise

      rescue Blurrily::Client::Error => e
        raise unless [
          'Server disconnected',
          'Server did not respect protocol'
        ].include?(e.message)

        desconectar

        if argv.first == 'FIND' && intentos.zero?
          intentos += 1
          registrar_reconexion(e)
          retry
        end

        raise
      end
    end
  end

  def desconectar
    @connection&.close
  rescue IOError, SystemCallError
    nil
  ensure
    @connection = nil
  end

  def registrar_reconexion(error)
    Rails.logger.warn(
      "[BLURRILY] Reconectando #{@db_name}: " \
      "#{error.class} - #{error.message}"
    )
  end

end