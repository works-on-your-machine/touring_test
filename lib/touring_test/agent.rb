# frozen_string_literal: true

require "httparty"
require "base64"
require "json"
require_relative "driver"

module TouringTest
  class Agent
    attr_reader :driver, :instruction

    def initialize(driver, instruction, max_steps: 15)
      @driver = driver
      @instruction = instruction
      @api_key = ENV.fetch("GEMINI_API_KEY")
      @max_steps = max_steps
      @conversation_history = []
      @log_file = setup_log_file
    end

    def run
      # Initial turn
      puts "[User] #{instruction}"
      screenshot_path, url = driver.capture_screenshot_and_url
      user_turn = build_user_turn(instruction, screenshot_path, url)
      @conversation_history << user_turn

      step_count = 0
      loop do
        if step_count >= @max_steps
          raise "Agent exceeded maximum steps (#{@max_steps}). Halting execution to prevent infinite loop."
        end
        step_count += 1
        puts "[Debug] === API Request Loop Iteration #{step_count}/#{@max_steps} ===" if debug?

        response = nil
        begin
          response = make_api_request(@conversation_history)
          model_turn = response.dig("candidates", 0, "content")
          
          if model_turn.nil?
            raise "Model response is nil or missing content"
          end
          
          @conversation_history << model_turn

          parts = model_turn["parts"] || []
          function_calls = parts.select { |part| part["functionCall"] }

          puts "[Debug] Found #{function_calls.size} function calls in response" if debug?
          break if function_calls.empty?

          function_responses = []
          function_calls.each_with_index do |part, idx|
            begin
              function_call = part["functionCall"]
              next if function_call.nil?

              puts "[Debug] Processing function call #{idx + 1}/#{function_calls.size}: #{function_call['name']}" if debug?
              driver.execute_action(function_call)
              screenshot_path, url = driver.capture_screenshot_and_url
              puts "[Debug] Screenshot saved to: #{screenshot_path}" if debug?

              # Each function response includes its own screenshot
              function_responses << {
                "functionResponse" => {
                  "name" => function_call["name"],
                  "response" => { "url" => url }
                }
              }
              function_responses << {
                "inline_data" => {
                  "mime_type" => "image/png",
                  "data" => encode_image(screenshot_path)
                }
              }
            rescue => e
              # Wrap error with context, preserving original exception
              wrapped_error = RuntimeError.new("Error executing function call #{idx + 1}: #{e.message}")
              wrapped_error.set_backtrace(e.backtrace)
              raise wrapped_error
            end
          end

          user_turn = { "role" => "user", "parts" => function_responses }
          @conversation_history << user_turn
        rescue => e
          handle_loop_error(response, step_count, "Error in loop iteration: #{e.message}", e)
          raise
        end
      end
    end

    private

    def debug?
      ENV['TOURING_TEST_DEBUG'] == 'true' || ENV['TOURING_TEST_DEBUG'] == '1'
    end

    def build_user_turn(text, screenshot_path, url, function_responses = [])
      parts = function_responses
      parts << { "text" => text } if text
      parts << { "inline_data" => { "mime_type" => "image/png", "data" => encode_image(screenshot_path) } }
      parts << { "text" => "URL: #{url}" }
      { "role" => "user", "parts" => parts }
    end

    def make_api_request(contents)
      model = "gemini-2.5-computer-use-preview-10-2025"
      api_url = "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=#{@api_key}"

      body = {
        "contents" => contents,
        "tools" => [{
          "computer_use" => {
            "environment" => "ENVIRONMENT_BROWSER"
          }
        }]
      }

      response = HTTParty.post(
        api_url,
        headers: { "Content-Type" => "application/json" },
        body: body.to_json
      )

      if response.success?
        parsed_response = response.parsed_response

        # Log full JSON to file
        log_api_call(body, parsed_response)

        # Print clean conversation to console
        print_conversation_update(parsed_response)

        parsed_response
      else
        error_message = "Gemini API error: #{response.code} - #{response.body}"
        raise StandardError, error_message
      end
    end

    def encode_image(path)
      Base64.strict_encode64(File.binread(path))
    end

    def setup_log_file
      log_dir = File.join(Dir.pwd, "tmp")
      FileUtils.mkdir_p(log_dir)
      File.join(log_dir, "gemini_api_log.jsonl")
    end

    def log_api_call(request, response)
      File.open(@log_file, "a") do |f|
        f.puts({
          timestamp: Time.now.iso8601,
          request: request,
          response: response
        }.to_json)
      end
    end

    def print_conversation_update(response)
      parts = response.dig("candidates", 0, "content", "parts") || []

      parts.each do |part|
        if part["text"]
          puts "[Model] #{part['text']}"
        end
      end
    end

    def handle_loop_error(response, step_count, error_message, exception = nil)
      puts "\n[ERROR] ========== Error in loop iteration #{step_count} =========="
      puts "[ERROR] #{error_message}"
      puts "[ERROR] Backtrace:" if exception
      if exception
        puts exception.backtrace.first(5).map { |line| "[ERROR]   #{line}" }.join("\n")
      end
      
      puts "\n[ERROR] Full model response:"
      puts JSON.pretty_generate(response) if response
      
      begin
        screenshot_path, url = driver.capture_screenshot_and_url
        puts "\n[ERROR] Screenshot captured at: #{screenshot_path}"
        puts "[ERROR] URL: #{url}"
      rescue => screenshot_error
        puts "\n[ERROR] Failed to capture screenshot: #{screenshot_error.message}"
      end
      
      puts "[ERROR] ================================================\n"
    end
  end
end
