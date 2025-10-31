# frozen_string_literal: true

require_relative "lib/touring_test/version"

Gem::Specification.new do |spec|
  spec.name = "touring_test"
  spec.version = TouringTest::VERSION
  spec.authors = ["Scott Werner"]
  spec.email = ["scott@sublayer.com"]

  spec.summary = "A Cucumber support gem for using Google's 'computer use' Gemini model."
  spec.description = "This gem provides a simple way to use Google's 'computer use' Gemini model within your Cucumber step definitions, allowing you to write high-level instructions for an AI agent to execute."
  spec.homepage = "https://github.com/stwerner92/touring_test"
  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/works-on-your-machine/touring_test"

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ Gemfile .gitignore .rspec spec/ .github/])
    end
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  spec.add_dependency "cucumber"
  spec.add_dependency "capybara"
  spec.add_dependency "httparty"
  spec.add_dependency "playwright-ruby-client"
end
