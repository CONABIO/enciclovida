
# Diagnóstico temporal de conexiones MySQL
# Compatible con ActiveRecord 7.0.x

if ENV["DEBUG_MYSQL_CONNECTIONS"] == "1"
  require "active_record/connection_adapters/mysql2_adapter"

  module MysqlConnectionDebug
    def new_client(config)
      logger = Logger.new($stdout)

      logger.warn(
        "[MYSQL DEBUG] ABRIENDO CONEXION " \
        "PID=#{Process.pid} " \
        "THREAD=#{Thread.current.object_id} " \
        "HOST=#{config[:host]} " \
        "DB=#{config[:database]}"
      )

      caller_locations(1, 12).each do |location|
        logger.warn(
          "[MYSQL DEBUG] #{location.path}:#{location.lineno}"
        )
      end

      super
    end
  end

  ActiveRecord::ConnectionAdapters::Mysql2Adapter.singleton_class.prepend(
    MysqlConnectionDebug
  )
end

