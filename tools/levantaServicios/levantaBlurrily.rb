require 'blurrily/server.rb'

Blurrily::Server.new(
  host: ENV.fetch('BLURRILY_BIND_HOST', '0.0.0.0'),
  directory: ENV.fetch(
    'BLURRILY_DATA_DIR',
    Rails.root.join('db', 'blurrily').to_s
  )
).start