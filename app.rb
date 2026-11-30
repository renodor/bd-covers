# frozen_string_literal: true

require 'sinatra'
require_relative 'notion'
require_relative 'bnf'
require_relative 'covers'

set :bind, '127.0.0.1' # listen on this machine only, whatever the environment

helpers do
  # Escapes HTML special characters so the text is displayed literally in a view.
  def h(text) = Rack::Utils.escape_html text.to_s
end

get '/' do
  @albums = Notion.albums
  erb :index
end

get '/albums/:id' do
  @album = Notion.album params['id']
  @editions = Covers.for_editions(Bnf.editions(@album[:title], @album[:authors]))
  erb :covers, layout: false
end

post '/albums/:id/cover' do
  updated_properties = Notion.update_album(
    params['id'],
    cover: Http.get(params.fetch('image_url')).body,
    cover_filename: "#{params['isbn13']}.jpg",
    isbn: params['isbn13'],
    year: params['year']
  )
  @message = "« #{params['title']} » mis à jour : #{updated_properties.join(', ')}."
  content_type 'text/vnd.turbo-stream.html'
  erb :chosen, layout: false
end
