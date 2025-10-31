# frozen_string_literal: true

require "spec_helper"
require "touring_test/agent"

RSpec.describe TouringTest::Agent do
  let(:driver) { double("Driver") }
  let(:agent) { described_class.new(driver, "test instruction") }
  let(:response_body) do
    {
      "candidates" => [
        {
          "content" => {
            "parts" => [
              { "functionCall" => { "name" => "test_action", "args" => {} } }
            ]
          }
        }
      ]
    }
  end
  let(:http_response) { double("HTTParty::Response", success?: true, parsed_response: response_body, code: 200, body: "error body") }

  before do
    allow(HTTParty).to receive(:post).and_return(http_response)
    allow(driver).to receive(:capture_screenshot_and_url).and_return(["path/to/screenshot.png", "http://example.com"])
    allow(driver).to receive(:execute_action)
    allow(File).to receive(:binread).and_return("fake image data")
  end

  describe "#run" do
    it "captures the screen, generates content, and executes the action" do
      no_function_call_response_body = { "candidates" => [{ "content" => { "parts" => [] } }] }
      allow(HTTParty).to receive(:post).and_return(
        double("HTTParty::Response", success?: true, parsed_response: response_body, code: 200),
        double("HTTParty::Response", success?: true, parsed_response: no_function_call_response_body, code: 200)
      )
      agent.run
      expect(driver).to have_received(:execute_action).with({ "name" => "test_action", "args" => {} })
    end

    it "raises an error if the api response is not success" do
      allow(http_response).to receive(:success?).and_return(false)
      expect { agent.run }.to raise_error(/Gemini API error/)
    end
  end
end
