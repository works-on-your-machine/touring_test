# frozen_string_literal: true

require_relative "agent"
require_relative "driver"

module TouringTest
  module WorldExtension
    def computer_use(instruction, root_path: Dir.pwd)
      driver = Driver.new(page, root_path: root_path)
      agent = Agent.new(driver, instruction)
      agent.run
    end
  end
end
