# frozen_string_literal: true

rails_env = ENV.fetch("RAILS_ENV", "development")

environment rails_env

max_threads = Integer(ENV.fetch("RAILS_MAX_THREADS", "5"))
min_threads = Integer(
  ENV.fetch("RAILS_MIN_THREADS", max_threads.to_s)
)

threads min_threads, max_threads

port Integer(ENV.fetch("PORT", "3000"))

if rails_env == "production"
  workers Integer(ENV.fetch("WEB_CONCURRENCY", "1"))
else
  workers 0
  worker_timeout 3600
end

pidfile ENV.fetch("PIDFILE", "tmp/pids/server.pid")

plugin :tmp_restart
