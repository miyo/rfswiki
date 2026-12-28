# frozen_string_literal: true

require_relative 'rss_maker'

module Plugin
  module Rss
    # 最近更新されたページのRSS 1.0（Dublin Core付き）を出力するアクションハンドラ
    class RSSMaker10 < RSSMaker
      private

      def content_type
        'application/xml'
      end

      def rss(wiki)
        url   = Util.escape_html(base_url(wiki))
        pages = pages(wiki)
        links = pages.map { |page| "   <rdf:li rdf:resource=\"#{page_url(url, page)}\" />\n" }
        front = wiki.config('frontpage')
        # トップページの参照を制限している場合は、見出しも公開しない
        desc  = headline(wiki.get_page(front)) if wiki.get_page_level(front).to_i.zero?
        <<~XML
          <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
          <rdf:RDF
           xmlns="http://purl.org/rss/1.0/"
           xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
           xmlns:dc="http://purl.org/dc/elements/1.1/"
           xml:lang="ja"
          >
          <channel rdf:about="#{url}?action=LIST">
           <title>#{Util.escape_html(wiki.config('site_title'))}</title>
           <link>#{url}</link>
           <description>#{Util.escape_html(desc)}</description>
           <dc:language>ja</dc:language>
           <dc:date>#{date(Time.now)}</dc:date>
           <items>
            <rdf:Seq>
          #{links.join}  </rdf:Seq>
           </items>
          </channel>
          #{pages.map { |page| item(wiki, url, page) }.join}</rdf:RDF>
        XML
      end

      def item(wiki, url, page)
        source   = wiki.get_page(page)
        desc     = headline(source)
        subjects = categories(wiki, source).map { |name| "    <dc:subject>#{Util.escape_html(name)}</dc:subject>\n" }
        "   <item rdf:about=\"#{page_url(url, page)}\">\n" \
          "    <title>#{Util.escape_html(page)}</title>\n" \
          "    <link>#{page_url(url, page)}</link>\n" \
          "#{"    <description>#{Util.escape_html(desc)}</description>\n" if desc}" \
          "    <dc:date>#{date(wiki.get_last_modified2(page))}</dc:date>\n" \
          "#{subjects.join}   </item>\n"
      end

      def page_url(url, page)
        "#{url}?page=#{Util.url_encode(page)}"
      end

      # 最初の見出し（なければnil）
      def headline(source)
        source[/!{1,3}[ \t]*(.+)/, 1]
      end

      # ページに設定されているカテゴリ（categoryプラグインの最初の引数）
      def categories(wiki, source)
        source.scan(/\{\{(category\s+.+?\}\})/).filter_map do |(text)|
          wiki.parse_inline_plugin(text)&.args&.first
        end
      end

      # W3CDTF形式の日時
      def date(time)
        Time.at(time.to_i).strftime('%Y-%m-%dT%H:%M:%S%:z')
      end
    end
  end
end
