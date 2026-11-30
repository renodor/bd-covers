# frozen_string_literal: true

require 'uri'
require 'rexml/document'
require_relative 'http'

module Bnf
  NAMESPACES = {'mxc' => 'info:lc/xmlns/marcxchange-v2'}.freeze

  class << self
    def editions(raw_title, authors)
      title, tome, integrale = parse_title(raw_title)
      normalized_title = normalize(title)

      queries = queries_for(title, authors)
      editions = search(queries.shift, normalized_title:, tome:, integrale:) until editions&.any? || queries.empty?

      ranked = editions.sort_by do |edition|
        [
          -edition[:score],
          !integrale && edition[:is_an_integrale] ? 1 : 0,
          !tome && edition[:tome] ? 1 : 0,
          -edition[:year].to_i
        ]
      end

      ranked.uniq { it[:isbn13] }.first(10)
    end

    def parse_title(raw)
      title = raw.tr('’', "'").strip
      integrale = title.match?(/int[ée]grale?\z/i)
      title = title.sub(/,?\s*int[ée]grale?\z/i, '').strip
      tome = title[/\d+\z/]&.to_i
      title = title.sub(/\s+\d+\z/, '')
      [title, tome, integrale]
    end

    def queries_for(title, authors)
      title = title.delete('"')
      title_filters = [%(bib.title adj "#{title}"), %(bib.title all "#{title}")]
      surnames = authors.map { it.delete('"').split.last }.compact
      comics_filter = 'bib.subject all "bandes dessinées"'

      queries = []
      if surnames.any?
        queries += title_filters.map { %(#{it} and bib.author any "#{surnames.join(' ')}" and #{comics_filter}) }
      end
      queries += title_filters.map { "#{it} and #{comics_filter}" }
      queries + title_filters
    end

    def search(query, normalized_title:, tome:, integrale:)
      url = 'https://catalogue.bnf.fr/api/SRU?version=1.2&operation=searchRetrieve&maximumRecords=100' \
            "&query=#{URI.encode_www_form_component(query)}"
      doc = REXML::Document.new(Http.get(url).body)

      editions = REXML::XPath.match(doc, '//mxc:record', NAMESPACES).map do |record|
        fields = REXML::XPath.match(record, 'mxc:datafield/mxc:subfield', NAMESPACES)
                             .group_by { "#{it.parent['tag']}#{it['code']}" }
                             .transform_values { |nodes| nodes.map { it.text.to_s.strip } }
        fields.default = []
        isbn13 = (fields['073a'] + fields['010a']).filter_map { to_isbn13(it) }.first

        edition = {
          title: fields['200a'].first.to_s,
          subtitle: fields['200e'].first,
          tome_title: fields['200i'].first,
          series: (fields['461t'] + fields['225a']).first,
          tome: (fields['461v'] + fields['200h']).filter_map { it[/\d+/] }.first&.to_i,
          authors: (fields['700a'] + fields['701a'] + fields['702a']).uniq.join(', '),
          year: (fields['210d'] + fields['214d'] + [fields['100a'].first.to_s[9, 4]]).join(' ')[/\d{4}/],
          isbn13:,
          isbn10: to_isbn10(isbn13),
          is_a_book: fields['200b'].empty? || fields['200b'].first.start_with?('Texte')
        }

        names = [
          edition[:title],
          "#{edition[:title]} #{edition[:tome_title]}",
          "#{edition[:title]} #{edition[:subtitle]}",
          edition[:series]
        ].map { normalize(it) }.reject(&:empty?)

        edition[:is_an_integrale] = names.any? { it.include?('integrale') }
        edition[:score] =
          if names.include?(normalized_title)
            2
          elsif names.any? { it.match?(normalized_title) || (it.length >= 4 && normalized_title.match?(it)) }
            1
          else
            0
          end

        edition
      end

      editions = editions.select { it[:is_a_book] && it[:isbn13] && it[:score].positive? }
      editions = editions.select { it[:tome] == tome } if tome
      editions = editions.select { it[:is_an_integrale] } if integrale
      editions
    end

    def normalize(text)
      text.to_s.unicode_normalize(:nfkd).gsub(/\p{Mn}/, '').downcase.gsub(/[^a-z0-9]+/, ' ').strip
    end

    def to_isbn13(isbn)
      isbn = isbn.delete('- ').upcase
      return isbn if isbn.match?(/\A97[89]\d{10}\z/)
      return nil unless isbn.match?(/\A\d{9}[\dX]\z/)

      core = "978#{isbn[0, 9]}"
      sum = core.chars.each_with_index.sum { |char, index| char.to_i * (index.even? ? 1 : 3) }
      core + ((10 - (sum % 10)) % 10).to_s
    end

    def to_isbn10(isbn13)
      return nil unless isbn13&.start_with?('978')

      core = isbn13[3, 9]
      sum = core.chars.each_with_index.sum { |char, index| char.to_i * (10 - index) }
      check = (11 - (sum % 11)) % 11
      core + (check == 10 ? 'X' : check.to_s)
    end
  end
end
