# frozen_string_literal: true

require "rails"

module TouringTest
  class Railtie < Rails::Railtie
    generators do |app|
      Rails::Generators.invoke "cucumber:install"
    end

    initializer "cucumber_gemini_computer_use.load" do
      ActiveSupport.on_load(:after_initialize) do
        support_file = Rails.root.join("features/support/touring_test.rb")
        unless File.exist?(support_file)
          File.open(support_file, "w") do |f|
            f.puts "# frozen_string_literal: true"
            f.puts ""
            f.puts "require 'touring_test'"
            f.puts ""
            f.puts "World(TouringTest::WorldExtension)"
          end
        end
      end
    end
  end
end
