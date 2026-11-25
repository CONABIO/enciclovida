ENV["RAILS_ENV"] ||= "test"

require File.expand_path("../../config/environment", __FILE__)
require "rails/test_help"
require "minitest/mock"

class ActiveSupport::TestCase
  # No comprobar migraciones automáticamente.
  # ActiveRecord::Migration.check_pending!

  # No cargar fixtures automáticamente.
  # fixtures :all
end