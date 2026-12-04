# frozen_string_literal: true

# rubocop:disable Layout/LineLength

source 'https://rubygems.org'

# Base architecture
gem 'kamal', '~> 2.10', require: false # Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem 'pg', '~> 1.6' # Use postgresql as the database for Active Record
gem 'puma', '~> 7.2' # Use the Puma web server [https://github.com/puma/puma]
gem 'rails', '~> 8.1.4.1' # Base framework
gem 'thruster', '~> 0.1', require: false # Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]

# CSS and JS related
gem 'cssbundling-rails', '~> 1.4' # Bundle and process CSS [https://github.com/rails/cssbundling-rails]
gem 'jsbundling-rails', '~> 1.3' # Bundle and transpile JavaScript [https://github.com/rails/jsbundling-rails]
gem 'propshaft', '~> 1.3' # The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem 'stimulus-rails', '~> 1.3' # Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem 'turbo-rails', '~> 2.0' # Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]

# For ActionCable, Rails.cache and ActiveJob
gem 'solid_cable', '~> 3.0' # Adapter for ActionCable (broadcasting data on the frontend)
gem 'solid_cache', '~> 1.0' # Adapter for Rails.cache (caching stuff)
gem 'solid_queue', '~> 1.3' # Adapter ActiveJob (queues)

# Others
gem 'bootsnap', '~> 1.23', require: false # Reduces boot times through caching; required in config/boot.rb
gem 'crass', '>= 1.0.8' # To adress 1.0.7 vulnerability
gem 'csv', '~> 3.3' # CSV generation for story-group configuration exports/imports
gem 'erb', '>= 6.0.4' # To address 6.0.2 vulnerability
gem 'haml-rails', '~> 3.0' # For easier writing HTML with embedded Ruby
gem 'image_processing', '~> 2.0' # Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
gem 'omniauth', '~> 2.1' # OAuth framework
gem 'omniauth-oauth', '~> 1.2' # OAuth 1.0
gem 'omniauth-rails_csrf_protection', '~> 2.0' # OAuth CSRF compatibility
gem 'pundit', '~> 2.5.2' # For roles managements
gem 'rack-attack', '~> 6.8.0' # For throttling incoming request in authentication
gem 'rails-i18n', '~> 8.0' # For internationalization [https://github.com/svenfuchs/rails-i18n]
gem 'rondo_form', '~> 1.0' # For nested forms
gem 'rqrcode', '~> 3.0' # For generating QR codes
gem 'ruby-vips', '~> 2.2' # processor for Active Storage variants and image analysis
gem 'tzinfo-data', '~> 1', platforms: %i[windows jruby] # Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem 'view_component', '~> 4.15' # Reusable, testable & encapsulated view components [https://viewcomponent.org/]

group :development, :test do
  gem 'brakeman', '~> 8.1', require: false # Static analysis for security vulnerabilities
  gem 'bundler-audit', '~> 0.9', require: false # Audits gems for known security defects
  gem 'cypress-on-rails', '~> 1.20' # Rails integration for Playwright E2E tests [https://github.com/shakacode/cypress-playwright-on-rails]
  gem 'debug', '~> 1.11', platforms: %i[mri windows] # Debugger
  gem 'factory_bot_rails', '~> 6.5' # For factories [https://github.com/thoughtbot/factory_bot_rails]
  gem 'haml_lint', '~> 0.78.0' # Linter for haml
  gem 'rubocop', '~> 1.84' # Linter
  gem 'rubocop-espago', '~> 1.2', require: false # Linter rules from Espago
  gem 'ruby-lsp', '~> 0.26' # Ruby LSP
end

group :development do
  gem 'better_errors', '~> 2.10' # Better error console
  gem 'binding_of_caller', '~> 2.0' # For interactive console
  gem 'letter_opener', '~> 1.10' # For e-mail handling in development [https://github.com/ryanb/letter_opener]
  gem 'letter_opener_web', '~> 3.0.0' # For browsing emails [https://github.com/fgrehm/letter_opener_web]
  gem 'web-console', '~> 4.3' # Use console on exceptions pages [https://github.com/rails/web-console]
end

group :test do
  gem 'mocha', '~> 3.1' # For mocking method responses
end

# rubocop:enable Layout/LineLength
