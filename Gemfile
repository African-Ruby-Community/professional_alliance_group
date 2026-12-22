# frozen_string_literal: true

source 'https://rubygems.org'

ruby '>= 4.0'

gem 'jekyll', '~> 4.4'
gem 'jekyll-datapage-generator', '~> 1.4'
gem 'jekyll-sitemap', '~> 1.4'
gem 'jekyll-terser', '~> 1.0'

# Liquid 4 needs this but does not declare it, and Ruby 3.4 and later do not load it by default
gem 'bigdecimal'

# Google Sheets sync
gem 'dotenv', '~> 3.1'
gem 'google-apis-sheets_v4', '~> 0.45'
gem 'googleauth', '~> 1.18'
gem 'jekyll_plugin_logger', '~> 2.1'

group :development do
  gem 'rubocop', '~> 1.93', require: false
  gem 'ruby-lsp', '~> 0.26', require: false
end
