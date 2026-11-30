# frozen_string_literal: true

require_relative 'http'

module Covers
  # _SCRM_ is the full-resolution scan, LZZZZZZZ is capped at 500 px tall
  AMAZON_SIZES = %w[_SCRM_ LZZZZZZZ].freeze

  class << self
    def for_editions(editions)
      threads = editions.map do |edition|
        Thread.new do
          urls = []
          if edition[:isbn10]
            amazon = AMAZON_SIZES.map { "https://images-na.ssl-images-amazon.com/images/P/#{edition[:isbn10]}.01.#{it}.jpg" }
                                 .find { image?(it) }
            urls << amazon if amazon
          end

          epagine = "https://images.epagine.fr/#{edition[:isbn13][-3..]}/#{edition[:isbn13]}_1_75.jpg"
          urls << epagine if image?(epagine)

          urls.map { edition.merge(image_url: it) }
        end
      end

      threads.flat_map(&:value).first(10)
    end

    def image?(url)
      response = Http.head(url)
      response['content-type'].to_s.start_with?('image/jpeg') && response['content-length'].to_i > 1000
    end
  end
end
