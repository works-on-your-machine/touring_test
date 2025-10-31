# frozen_string_literal: true

require "capybara"
require "fileutils"

module TouringTest
  class Driver
    attr_reader :session

    def initialize(session, root_path:)
      @session = session
      @screenshot_dir = File.join(root_path, "tmp", "screenshots")
      @screenshot_count = 0
      @last_screenshot_path = nil
      FileUtils.mkdir_p(@screenshot_dir)
      FileUtils.rm_f(Dir.glob("#{@screenshot_dir}/*")) # Clear old screenshots
    end

    def capture_screenshot_and_url
      [capture_screenshot, session.current_url]
    end

    def execute_action(function_call)
      action_name = function_call["name"].to_sym
      args = function_call["args"].transform_keys(&:to_sym)

      puts "[Action] #{action_name}(#{args.map { |k, v| "#{k}: #{v.inspect}" }.join(', ')})"

      if respond_to?(action_name, true)
        send(action_name, **args)
      else
        raise "Unknown action: #{action_name}"
      end
    end

    private

    def debug?
      ENV['TOURING_TEST_DEBUG'] == 'true' || ENV['TOURING_TEST_DEBUG'] == '1'
    end

    def find_element_at(x, y)
      # Search in reverse to find the most specific (innermost) element
      session.all('*').to_a.reverse.find do |el|
        rect = session.evaluate_script("arguments[0].getBoundingClientRect()", el)
        rect['left'] <= x && x <= rect['right'] && rect['top'] <= y && y <= rect['bottom']
      end
    end

    def capture_screenshot
      @screenshot_count += 1
      path = File.join(@screenshot_dir, "step_#{@screenshot_count}.png")

      begin
        session.save_screenshot(path)
        @last_screenshot_path = path

        if debug?
          # Verify the file was actually created
          if File.exist?(path)
            file_size = File.size(path)
            puts "[Debug] Screenshot captured: #{path} (#{file_size} bytes, count: #{@screenshot_count})"
          else
            puts "[Debug] WARNING: File not created at #{path}"
          end
        end
      rescue => e
        puts "[Error] Failed to save screenshot: #{e.message}"
        puts "[Error] #{e.backtrace.first(3).join("\n")}" if debug?
        raise
      end

      path
    end

    def denormalize_coordinates(x, y)
      # Use screenshot dimensions instead of window size to account for device pixel ratio
      require 'open3'
      if @last_screenshot_path && File.exist?(@last_screenshot_path)
        stdout, _stderr, _status = Open3.capture3("file", @last_screenshot_path)
        if stdout =~ /(\d+) x (\d+)/
          width = $1.to_i
          height = $2.to_i
          return [(x / 1000.0 * width).round, (y / 1000.0 * height).round]
        end
      end

      # Fallback to window size
      width = session.current_window.size[0]
      height = session.current_window.size[1]
      [(x / 1000.0 * width).round, (y / 1000.0 * height).round]
    end

    # Supported UI Actions

    def click_at(x:, y:)
      x, y = denormalize_coordinates(x, y)
      element = find_element_at(x, y)
      if element
        element.click
      else
        puts "[Warning] No element found at (#{x}, #{y}) to click."
      end
    end

    def type_text_at(x:, y:, text:, press_enter: false, clear_before_typing: false)
      x, y = denormalize_coordinates(x, y)
      element = find_element_at(x, y)
      if element
        element.click  # Focus the element first
        if clear_before_typing
          element.send_keys([:control, 'a'], :backspace)
        end
        element.send_keys(text)
        element.send_keys(:enter) if press_enter
      else
        puts "[Warning] No element found at (#{x}, #{y}) to type in."
      end
    end

    def hover_at(x:, y:)
      x, y = denormalize_coordinates(x, y)
      element = find_element_at(x, y)
      if element
        element.hover
      else
        puts "[Warning] No element found at (#{x}, #{y}) to hover over."
      end
    end

    def scroll_document(direction:)
      case direction.to_s.upcase
      when "UP"
        session.execute_script("window.scrollBy(0, -window.innerHeight)")
      when "DOWN"
        session.execute_script("window.scrollBy(0, window.innerHeight)")
      when "LEFT"
        session.execute_script("window.scrollBy(-window.innerWidth, 0)")
      when "RIGHT"
        session.execute_script("window.scrollBy(window.innerWidth, 0)")
      else
        raise "Unknown scroll direction: #{direction}"
      end
    end

    def drag_and_drop(start_x:, start_y:, end_x:, end_y:)
      start_x, start_y = denormalize_coordinates(start_x, start_y)
      end_x, end_y = denormalize_coordinates(end_x, end_y)

      element_to_drag = find_element_at(start_x, start_y)
      target_element = find_element_at(end_x, end_y)

      if element_to_drag
        if target_element
          element_to_drag.drag_to(target_element)
        else
          # Fallback if no specific target, drag by offset
          session.driver.browser.action.drag_and_drop_by(element_to_drag.native, end_x - start_x, end_y - start_y).perform
        end
      else
        puts "[Warning] No element found at (#{start_x}, #{start_y}) to drag."
      end
    end

    def scroll_at(x:, y:, direction:)
      x, y = denormalize_coordinates(x, y)
      element = find_element_at(x, y)
      if element
        case direction.to_s.upcase
        when "UP"
          session.execute_script("arguments[0].scrollTop -= arguments[0].clientHeight", element)
        when "DOWN"
          session.execute_script("arguments[0].scrollTop += arguments[0].clientHeight", element)
        when "LEFT"
          session.execute_script("arguments[0].scrollLeft -= arguments[0].clientWidth", element)
        when "RIGHT"
          session.execute_script("arguments[0].scrollLeft += arguments[0].clientWidth", element)
        else
          raise "Unknown scroll direction: #{direction}"
        end
      else
        puts "[Warning] No element found at (#{x}, #{y}) to scroll."
      end
    end

    def navigate(url:)
      session.visit(url)
    end

    def go_back
      session.go_back
    end

    def go_forward
      session.go_forward
    end

    def wait_5_seconds
      sleep 5
    end

    def key_combination(keys:)
      # keys can be a string like "enter" or "ctrl+a"
      # Convert to Capybara format
      key_array = keys.split('+').map do |k|
        case k.strip.downcase
        when 'ctrl', 'control' then :control
        when 'shift' then :shift
        when 'alt', 'option' then :alt
        when 'cmd', 'command', 'meta' then :command
        when 'enter', 'return' then :enter
        when 'tab' then :tab
        when 'escape', 'esc' then :escape
        when 'backspace' then :backspace
        when 'delete' then :delete
        else k
        end
      end

      session.send_keys(key_array)
    end
  end
end
