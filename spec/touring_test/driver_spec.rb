# frozen_string_literal: true

require "spec_helper"
require "touring_test/driver"

RSpec.describe TouringTest::Driver do
  let(:session) { double("Capybara::Session") }
  let(:driver) { described_class.new(session, root_path: "/tmp") }

  describe "#capture_screenshot_and_url" do
    it "captures a screenshot and returns the path and current URL" do
      allow(session).to receive(:save_screenshot)
      allow(session).to receive(:current_url).and_return("http://example.com")

      path, url = driver.capture_screenshot_and_url

      expect(path).to match(/\.png$/)
      expect(url).to eq("http://example.com")
    end
  end

  describe "#execute_action" do
    let(:function_call) { { "name" => "click_at", "args" => { "x" => 100, "y" => 200 } } }

    it "calls the corresponding method" do
      expect(driver).to receive(:click_at).with(x: 100, y: 200)
      driver.execute_action(function_call)
    end

    it "raises an error for unknown actions" do
      function_call["name"] = "unknown_action"
      expect { driver.execute_action(function_call) }.to raise_error("Unknown action: unknown_action")
    end
  end

  describe "#scroll_at" do
    let(:element) { double("Capybara::Node::Element") }

    before do
      allow(driver).to receive(:find_element_at).and_return(element)
      allow(driver).to receive(:denormalize_coordinates).and_return([100, 200])
    end

    it "scrolls down" do
      expect(session).to receive(:execute_script).with("arguments[0].scrollTop += arguments[0].clientHeight", element)
      driver.send(:scroll_at, x: 100, y: 200, direction: "DOWN")
    end

    it "scrolls up" do
      expect(session).to receive(:execute_script).with("arguments[0].scrollTop -= arguments[0].clientHeight", element)
      driver.send(:scroll_at, x: 100, y: 200, direction: "UP")
    end

    it "scrolls right" do
      expect(session).to receive(:execute_script).with("arguments[0].scrollLeft += arguments[0].clientWidth", element)
      driver.send(:scroll_at, x: 100, y: 200, direction: "RIGHT")
    end

    it "scrolls left" do
      expect(session).to receive(:execute_script).with("arguments[0].scrollLeft -= arguments[0].clientWidth", element)
      driver.send(:scroll_at, x: 100, y: 200, direction: "LEFT")
    end
  end

  describe "#drag_and_drop" do
    let(:element_to_drag) { double("Capybara::Node::Element") }
    let(:target_element) { double("Capybara::Node::Element") }

    before do
      allow(driver).to receive(:denormalize_coordinates).and_return([100, 200], [300, 400])
      allow(driver).to receive(:find_element_at).with(100, 200).and_return(element_to_drag)
      allow(driver).to receive(:find_element_at).with(300, 400).and_return(target_element)
    end

    it "drags an element to a target element" do
      expect(element_to_drag).to receive(:drag_to).with(target_element)
      driver.send(:drag_and_drop, start_x: 100, start_y: 200, end_x: 300, end_y: 400)
    end
  end
end
