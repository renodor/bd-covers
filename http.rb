# frozen_string_literal: true

require 'net/http'
require 'json'
require 'stringio'

module Http
  class << self
    def get(url, headers: {}) = request(Net::HTTP::Get, url, headers:)
    def head(url, headers: {}) = request(Net::HTTP::Head, url, headers:)
    def post(url, json: nil, file: nil, headers: {}) = request(Net::HTTP::Post, url, json:, file:, headers:)
    def patch(url, json: nil, headers: {}) = request(Net::HTTP::Patch, url, json:, headers:)

    def request(klass, url, headers:, json: nil, file: nil)
      uri = URI(url)
      request = klass.new(uri, headers)
      if file
        part = ['file', StringIO.new(file[:content]), file.slice(:filename, :content_type)]
        request.set_form([part], 'multipart/form-data')
      end
      if json
        request['Content-Type'] = 'application/json'
        request.body = json.to_json
      end

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 10) { it.request(request) }
      unless response.is_a?(Net::HTTPSuccess)
        raise "#{klass::METHOD} #{url} returned HTTP #{response.code}: #{response.body.to_s[0, 300]}"
      end
      return JSON.parse(response.body) if response['content-type'].to_s.start_with?('application/json')

      response
    end
  end
end
