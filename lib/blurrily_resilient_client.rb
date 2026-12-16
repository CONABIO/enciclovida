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

  PROTOCOL_ERRORS = [
    'Server disconnected',
    'Server did not respect protocol',
    'Unknown command'
  ].freeze

  def initialize(options = {})
    super(options)
    @mutex = Mutex.new
    @connection_pid = Process.pid
  end

  private

  def send_cmd_and_get_results(argv)
    verificar_proceso

    argv.each do |argumento|
      if argumento.to_s.match?(/[\r\n\t]/)
        return [] if argv.first == 'FIND'

        raise ArgumentError, 'Invalid Blurrily protocol argument'
      end
    end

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
        desconectar

        if PROTOCOL_ERRORS.include?(e.message) &&
           argv.first == 'FIND' &&
           intentos.zero?

          intentos += 1
          registrar_reconexion(e)
          retry
        end

        raise
      end
    end
  end

  def verificar_proceso
    return if @connection_pid == Process.pid

    desconectar
    @mutex = Mutex.new
    @connection_pid = Process.pid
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
