# frozen_string_literal: true

require 'google/apis/sheets_v4'
require 'googleauth'
require 'json'
require 'fileutils'
require 'dotenv'
require 'jekyll'
require 'jekyll_plugin_logger'
require 'stringio'

Dotenv.load if File.exist?('.env') # Load .env variables

# Folder to store remote sheet data
DATA_FOLDER = '_data/new_remote'
FileUtils.mkdir_p(DATA_FOLDER)

# Path to your service account JSON file
CREDENTIALS_PATH = ENV.fetch('CREDENTIALS_PATH', './service_acc.json')
SERVICE_ACCOUNT_JSON = ENV.fetch('SERVICE_ACCOUNT_JSON', nil)
APPLICATION_NAME = ENV.fetch('APPLICATION_NAME', 'GoogleSheetsSync')
SPREADSHEET_ID = ENV.fetch('SPREADSHEET_ID', nil)
SHEETS = begin
  raw = ENV.fetch('SHEETS', nil)
  if raw.nil? || raw.strip.empty?
    []
  elsif raw.strip.start_with?('[')
    normalized = raw.gsub("'", '"')
    JSON.parse(normalized)
  else
    raw.split(',').map(&:strip)
  end
end
# The only member columns that are published, along with their translations such as "Full Bio (FR)".
# Any other column, such as contact details, stays in the Google Sheet.
PUBLIC_MEMBER_COLUMNS = [
  'Member Number', 'Full Name', 'Headline', 'Short Bio (150 chars)', 'Full Bio', 'Image URL',
  'Website 1', 'Website 2', 'Social Media Link 1', 'Social Media Link 2', 'permalink'
].freeze
# The only member fields that collaboration pages need. Everything else is left out.
COLLABORATOR_FIELDS = ['Full Name', 'Headline', 'Image URL', 'permalink'].freeze
# Extra site languages. A column such as "Full Bio (FR)" replaces "Full Bio" on the French pages.
# When the translated column is missing or empty, the original text is used.
TRANSLATIONS = %w[fr].freeze
TRANSLATED_SHEETS = %w[members collaborations about_the_group].freeze
SCOPE = ['https://www.googleapis.com/auth/spreadsheets.readonly'].freeze

# Authorize with service account
def authorize_google_sheets(path, json_string)
  cred_io = if json_string && !json_string.empty?
              Jekyll.logger.info 'GoogleServiceAccount:', 'Using service account'
              StringIO.new(json_string)
            elsif path && File.exist?(path)
              Jekyll.logger.info 'GoogleServiceAccount:', 'Developing locally'
              File.open(path)
            else
              abort 'No valid credentials.'
            end

  Google::Auth::ServiceAccountCredentials.make_creds(
    json_key_io: cred_io,
    scope: SCOPE
  ).tap(&:fetch_access_token!)
end

def load_members_index
  members_path = File.join(DATA_FOLDER, 'members.json')
  return nil unless File.exist?(members_path)

  begin
    members_data = JSON.parse(File.read(members_path))
    members_data.to_h { |member| [member['Member Number'], member] }
  rescue StandardError => e
    warn "Failed to load members.json for collaborator mapping: #{e.message}"
    nil
  end
end

def process_google_drive_image_url(item)
  url = item['Image URL']&.strip
  return if url.nil? || url.empty?

  # Combine regex patterns for cleaner matching
  file_id = url[%r{https://drive\.google\.com/(?:file/d/|open\?id=|uc\?id=)([^/&?]+)}, 1]
  return unless file_id

  # Use standard image-serving URL format
  item['Image URL'] = "https://lh3.googleusercontent.com/d/#{file_id}=w1000"
end

def generate_member_permalink(item)
  name = item['Full Name'].to_s
  return if name.strip.empty?

  slug = name.downcase.split.join('-')
  item['permalink'] = "/members/#{slug}/"
end

def map_collaborators(item, members_by_number)
  return unless members_by_number && item['Collaborators'] && !item['Collaborators'].to_s.strip.empty?

  codes = item['Collaborators'].split(',').map(&:strip)
  item['collaborators'] = codes.filter_map { |code| members_by_number[code]&.slice(*COLLABORATOR_FIELDS) }
end

def process_sheet_data(data, members_by_number)
  data.each do |item|
    process_google_drive_image_url(item)
    generate_member_permalink(item)
    map_collaborators(item, members_by_number)
  end
end

def keep_public_member_columns(data)
  suffixes = [''] + TRANSLATIONS.map { |lang| " (#{lang.upcase})" }
  allowed = PUBLIC_MEMBER_COLUMNS.product(suffixes).map(&:join)
  skipped = data.flat_map(&:keys).uniq - allowed
  Jekyll.logger.info 'Members:', "Columns not published: #{skipped.join(', ')}" if skipped.any?
  data.map { |member| member.slice(*allowed) }
end

def translated_columns(item, lang)
  suffix = " (#{lang.upcase})"
  item.select { |column, value| column.to_s.end_with?(suffix) && !value.to_s.strip.empty? }
      .transform_keys { |column| column.delete_suffix(suffix) }
end

def localize_item(item, lang)
  localized = item.merge(translated_columns(item, lang), 'lang' => lang)
  localized['permalink'] = "/#{lang}#{item['permalink']}" if item['permalink']
  people = item['collaborators']
  localized['collaborators'] = people.map { |person| localize_item(person, lang) } if people
  localized
end

def write_data(name, data)
  File.write("#{DATA_FOLDER}/#{name}.json", JSON.pretty_generate(data))
end

def requires_collaborator_resolution?(sheet)
  %w[collaborators collaborations].include?(sheet.to_s.downcase)
end

# Initialize Sheets API
service = Google::Apis::SheetsV4::SheetsService.new
service.authorization = authorize_google_sheets(CREDENTIALS_PATH, SERVICE_ACCOUNT_JSON)

SHEETS.each do |sheet|
  response = service.get_spreadsheet_values(SPREADSHEET_ID, sheet)

  # Convert to JSON
  values = response.values
  headers = values.first
  data = values[1..].map { |row| headers.zip(row).to_h }

  # Preload members index if this sheet requires collaborator resolution
  members_by_number = requires_collaborator_resolution?(sheet) ? load_members_index : nil

  process_sheet_data(data, members_by_number)
  data = keep_public_member_columns(data) if sheet.to_s.downcase == 'members'

  write_data(sheet, data)
  next unless TRANSLATED_SHEETS.include?(sheet.to_s.downcase)

  TRANSLATIONS.each { |lang| write_data("#{sheet}_#{lang}", data.map { |item| localize_item(item, lang) }) }
end
