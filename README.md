# BD Covers

A small Sinatra app that fills in the missing covers of a comics collection kept in Notion. It lists the albums without a cover, searches the BnF catalogue for their editions, shows the covers found for each ISBN, and uploads the one you click to the Notion page.

## Requirements

- Ruby 4.0.9 (see `.ruby-version`), with `bundle install`.
- A Notion integration token in `NOTION_TOKEN`, with access to the collection.
- The Notion data source id is hardcoded in `notion.rb`. The pages must have these properties: `Titre` (title), `authors-rollup` (rollup of the authors' titles), `Couverture` (files), `A acheter` (checkbox), `ISBN` (text) and `Année` (number).

## Running

```sh
NOTION_TOKEN=secret_... bundle exec ruby app.rb
```

Then open http://127.0.0.1:4567. The server only listens on localhost. `bundle exec rubocop` lints the code.

## How it works

1. `Notion.albums` lists the pages with an empty `Couverture` and `A acheter` unchecked.
2. Clicking an album runs `Bnf.editions`, which queries the BnF SRU API with the title, the authors' surnames and the "bandes dessinées" subject, loosening the query until something comes back. Results are scored on how well their title or series matches, filtered on the tome number or the "intégrale" suffix, and capped at ten editions.
3. `Covers.for_editions` looks each edition up on two image services keyed by ISBN: Amazon, which takes the ISBN-10 and serves the largest scans, and ePagine, the CDN of French independent bookshops, which takes the ISBN-13 and is the only option for 979 ISBNs. At most ten covers are shown.
4. Clicking a cover downloads the image and uploads it to the page, and fills `ISBN` and `Année` if they are empty.
