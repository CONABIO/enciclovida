
source 'https://rubygems.org'

# ==========================================================
# ENCICLOVIDA - GEMFILE
# Rails 8.1 + Solid Queue
# ==========================================================

gem 'actionpack-action_caching', '1.2.2'
gem 'activerecord-session_store', '~> 2.0'
gem 'activerecord-import'

gem 'ancestry',
    git: 'https://github.com/calonsot/ancestry.git',
    ref: 'bfadb2c'

gem 'caxlsx', '~> 4.3'
gem 'caxlsx_rails'
gem 'bootstrap', '~> 4.5.0'
gem 'mini_magick', '~> 5.1'
gem 'cocoon'
gem 'coffee-rails', '~> 4.2'

gem 'rails', '~> 8.1.4', '>= 8.1.4.1'
gem 'daemons', '1.0.10'

# Trabajos en segundo plano
gem 'solid_queue'

gem 'elasticsearch-model'
gem 'elasticsearch-rails'
gem 'devise', '~> 5.0', '>= 5.0.4'
gem 'exifr'
gem 'font-awesome-rails', '4.7.0.9'
gem 'formtastic'
gem 'haml'
gem 'htmlentities'
gem 'i18n-js', '~> 3.9'
gem 'jbuilder', '~> 2.5'
gem 'jquery-rails'
gem 'jquery-ui-rails'

gem 'levenshtein-ffi', require: 'levenshtein'
gem 'ffi', '1.15.5'

gem 'mail'
gem 'mime-types'
gem 'mini_racer', '~> 0.8.0'
gem 'mysql2', '~> 0.5.6'
gem 'nokogiri', '>= 1.13.9', '< 2.0'
gem 'optimist'
gem 'httparty'
gem 'pg', '~> 1.5.0'
gem 'puma', '~> 7.2.3'
gem 'rack', '~> 3.2.0'
gem 'rack-session', '~> 2.0'
gem 'rackup', '~> 2.0'
gem 'rails-erd'
gem 'railties'
gem 'rake', '>= 12.3.3'
gem 'recaptcha', require: 'recaptcha/rails'
gem 'rest-client', require: 'rest_client'
gem 'rinku', require: 'rails_rinku'
gem 'roo', '~> 3.0', require: 'roo'
gem 'rubyXL', '~> 3.4', '>= 3.4.35', require: 'rubyXL'
gem 'rubyzip', '~> 3.4', require: 'zip'
gem 'sass-rails', '~> 6.0'
gem 'savon', '~> 2.17.5'
gem 'seed_dump'
gem 'simple_form', '>= 5.0.0'
gem 'soulmate', path: 'vendor/gems/soulmate'
gem 'turbolinks', '~> 5'
gem 'terser', '~> 1.2'
gem 'vinted-blurrily', require: 'blurrily/server.rb'
gem 'wash_out'
gem 'whenever', require: false

# Generacion de PDF
gem 'wicked_pdf', '~> 2.8'


# ==========================================================
# DOCUMENTACION
# ==========================================================

group :doc do
  gem 'sdoc', require: false
end

# ==========================================================
# DESARROLLO Y PRUEBAS
# ==========================================================

group :development, :test do
  gem 'byebug', platforms: [:mri, :mingw, :x64_mingw]
  gem 'capybara', '~> 3.40'
  gem 'selenium-webdriver', '~> 4.14'
end

# ==========================================================
# SOLO DESARROLLO
# ==========================================================

group :development do
  gem 'web-console', '>= 3.3.0'
  gem 'listen', '>= 3.0.5', '< 3.2'
  gem 'spring'
  gem 'spring-watcher-listen', '~> 2.0.0'
end

# ==========================================================
# FUENTES GITHUB
# ==========================================================

git_source(:github) do |repo_name|
  repo_name = "#{repo_name}/#{repo_name}" unless repo_name.include?("/")
  "https://github.com/#{repo_name}.git"
end

# Compatibilidad con Ruby 3.4
gem 'csv'
