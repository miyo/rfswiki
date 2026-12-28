# frozen_string_literal: true

require 'cgi'

module Plugin
  module Rss
    # 外部サーバにあるRSSを取得して一覧表示します。
    #
    #   {{rss RSSのURL}}
    class RSS
      CACHE_SECONDS = 60 * 60
      MAX_ITEMS     = 50

      # RSSのバージョン => 日付として表示する要素
      DATE_TAGS = { '0.91' => 'description', '1.0' => 'dc:date', '2.0' => 'pubDate' }.freeze

      def paragraph(wiki, url = nil)
        return Util.paragraph_error('RSSのURLが指定されていません。') if url.to_s.empty?

        xml = fetch(wiki, url)
        xml ? to_html(xml) : Util.paragraph_error('XMLファイルではありません。')
      end

      private

      # RSSの内容（UTF-8）。取得できなければ古いキャッシュを使い、それもなければnilを返す。
      def fetch(wiki, url)
        cache = cache_file(wiki, url)
        saved = File.exist?(cache)
        unless saved && File.mtime(cache) > Time.now - CACHE_SECONDS
          content = Util.get_response(wiki, url)
          if content.b.match?(/<(?:rss|rdf:RDF)[\s>]/in)
            File.binwrite("#{cache}.tmp", content)
            File.rename("#{cache}.tmp", cache)
            saved = true
          end
        end
        decode(File.binread(cache)) if saved
      end

      def cache_file(wiki, url)
        name = Util.url_encode(url)
        name = Digest::MD5.hexdigest(name) if name.length > 200 # ファイル名の長さの制限
        "#{wiki.config('log_dir')}/#{name}.rss"
      end

      def decode(xml)
        name = xml[/\A[^>]*encoding=["'](.+?)["']/n, 1].to_s
        encoding = case name.upcase
                   when '', 'UTF-8' then return Util.guess_utf8(xml)
                   when 'SHIFT_JIS', 'SJIS', 'X-SJIS', 'WINDOWS-31J', 'MS932', 'CP932' then Encoding::Windows_31J
                   when 'EUC-JP' then Encoding::CP51932
                   when 'ISO-2022-JP', 'JIS' then Encoding::CP50221
                   else return Util.guess_utf8(xml)
                   end
        xml.encode(Encoding::UTF_8, encoding, invalid: :replace, undef: :replace)
      end

      def to_html(xml)
        date_tag = DATE_TAGS[xml[/<rss\s[^>]*?version=["'](.*?)["']/i, 1] || '1.0']
        items    = xml.scan(%r{<item[ >](.+?)</item}mi).first(MAX_ITEMS).map do |(item)|
          title = Util.escape_html(element(item, 'title'))
          link  = element(item, 'link')
          date  = date_tag ? element(item, date_tag) : ''
          # 外部から取得した値なので、javascript:などのURLはリンクにしない
          title = "<a href=\"#{Util.escape_html(link)}\">#{title}</a>" if link.match?(%r{\Ahttps?://}i)
          "<li>#{title}#{" - #{Util.escape_html(date)}" unless date.empty?}</li>\n"
        end
        "<ul>\n#{items.join}</ul>\n"
      end

      # 要素の内容（タグを除いた文字列）
      def element(item, name)
        text = item[%r{<#{name}(?:\s[^>]*)?>(.*?)</#{name}\s*>}mi, 1].to_s
        text = text.gsub(/<!\[CDATA\[(.*?)\]\]>/m) { ::CGI.escapeHTML($1) }
        Util.trim(Util.delete_tag(::CGI.unescapeHTML(text)))
      end
    end
  end
end
