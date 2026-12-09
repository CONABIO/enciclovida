Gem::Specification.new do |spec|
  spec.name = 'soulmate'
  spec.version = '1.1.0'
  spec.authors = ['Eric Waller']
  spec.summary = 'Soulmate autocomplete engine for EncicloVida'
  spec.description = 'Redis autocomplete engine without the Sinatra HTTP server'
  spec.homepage = 'https://github.com/seatgeek/soulmate'
  spec.license = 'MIT'

  spec.files = Dir['lib/**/*.rb'] + %w[
    LICENSE.txt
    README.markdown
  ]

  spec.require_paths = ['lib']

  spec.add_runtime_dependency 'multi_json', '>= 1.0'
  spec.add_runtime_dependency 'redis', '>= 3.0', '< 5'
end
