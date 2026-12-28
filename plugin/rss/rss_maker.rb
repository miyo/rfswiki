# frozen_string_literal: true

module Plugin
  module Rss
    # 最近更新されたページのRSS 0.91を出力するアクションハンドラ
    #
    # ほかのバージョンは、このクラスを継承してcontent_typeとrssを実装する。
    class RSSMaker
      MAX_ITEMS = 15

      def do_action(wiki)
        # 誰でも読めるものなので、サイト全体の参照を制限している場合は出力しない
        return wiki.error(403, '参照権限がありません。') if wiki.get_can_show_max.negative?

        $stdout.print "Content-Type: #{content_type}\n\n#{rss(wiki)}".b
        exit
      end

      # initializeフック
      def hook(wiki, _name)
        wiki.add_head_info('<link rel="alternate" type="application/rss+xml" title="RSS" ' \
                           "href=\"#{wiki.create_url('action' => 'RSS')}\">")
      end

      private

      def content_type
        'text/xml'
      end

      def rss(wiki)
        url   = Util.escape_html(base_url(wiki))
        title = Util.escape_html(wiki.config('site_title'))
        items = pages(wiki).map do |page|
          date = Time.at(wiki.get_last_modified2(page).to_i).strftime('%Y/%m/%d %H:%M:%S')
          "    <item>\n" \
            "      <title>#{Util.escape_html(page)}</title>\n" \
            "      <link>#{url}?page=#{Util.url_encode(page)}</link>\n" \
            "      <description>#{date}</description>\n" \
            "    </item>\n"
        end
        Util.to_euc(<<~XML)
          <?xml version="1.0" encoding="EUC-JP"?>
          <!DOCTYPE rss PUBLIC "-//Netscape Communications//DTD RSS 0.91//EN"
                      "http://my.netscape.com/publish/formats/rss-0.91.dtd">
          <rss version="0.91">
            <channel>
              <title>#{title}</title>
              <link>#{url}?action=RSS</link>
              <description>#{title} RecentChanges</description>
              <language>ja</language>
          #{items.join}  </channel>
          </rss>
        XML
      end

      # WikiのURL（パラメータより前の部分）
      def base_url(wiki)
        host = wiki.config('server_host').to_s
        cgi  = wiki.get_cgi
        host.empty? ? cgi.url(path_info: true) : host + cgi.url(absolute: true, path_info: true)
      end

      # 公開されているページの新着順の一覧
      def pages(wiki)
        wiki.get_page_list(sort: 'last_modified').lazy
            .select { |page| wiki.get_page_level(page).to_i.zero? }.first(MAX_ITEMS)
      end
    end
  end
end
