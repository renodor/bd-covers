# frozen_string_literal: true

require_relative 'http'

module Notion
  API_URL = 'https://api.notion.com/v1'
  HEADERS = {'Authorization' => "Bearer #{ENV.fetch('NOTION_TOKEN')}", 'Notion-Version' => '2025-09-03'}.freeze

  class << self
    def albums
      pages = []
      start_cursor = nil
      filter = {
        and: [
          {property: 'Couverture', files: {is_empty: true}},
          {property: 'A acheter', checkbox: {equals: false}}
        ]
      }

      loop do
        body = {page_size: 100, start_cursor:, filter:}.compact
        data = Http.post(
          "#{API_URL}/data_sources/60acd98e-0ba6-4cba-855a-dbcdc89ce920/query",
          json: body,
          headers: HEADERS
        )
        pages.concat data['results']
        start_cursor = data['next_cursor']
        break unless data['has_more']
      end

      pages.map { parse_album(it) }.sort_by { it[:title].downcase }
    end

    def album(page_id) = parse_album(Http.get("#{API_URL}/pages/#{page_id}", headers: HEADERS))

    def parse_album(page)
      title = page.dig('properties', 'Titre', 'title', 0, 'plain_text') || ''
      authors = page.dig('properties', 'authors-rollup', 'rollup', 'array')
                    &.map { it.dig('title', 0, 'plain_text') } || []

      {id: page['id'], title:, authors:, url: page['url']}
    end

    def update_album(page_id, cover:, cover_filename:, isbn:, year:)
      upload_id = Http.post(
        "#{API_URL}/file_uploads",
        json: {filename: cover_filename, content_type: 'image/jpeg'},
        headers: HEADERS
      )['id']

      Http.post(
        "#{API_URL}/file_uploads/#{upload_id}/send",
        file: {content: cover, filename: cover_filename, content_type: 'image/jpeg'},
        headers: HEADERS
      )

      current = Http.get("#{API_URL}/pages/#{page_id}", headers: HEADERS)['properties']
      properties = {
        'Couverture' => {files: [{type: 'file_upload', file_upload: {id: upload_id}, name: cover_filename}]}
      }
      properties['ISBN'] = {rich_text: [{text: {content: isbn}}]} if current.dig('ISBN', 'rich_text').empty?
      properties['Année'] = {number: year.to_i} if year && !current.dig('Année', 'number')

      Http.patch(
        "#{API_URL}/pages/#{page_id}",
        json: {properties:},
        headers: HEADERS
      )

      properties.keys
    end
  end
end
