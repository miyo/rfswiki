# frozen_string_literal: true

module Plugin
  module Info
    # 本日のリンク元を表示します。
    #
    #   {{todayslink}}
    #
    # オプションで表示件数を指定することもできます。
    #
    #   {{todayslink 10}}
    #
    # また、vオプションをつけるとリンク元のURLを表示することもできます。
    #
    #   {{todayslink 10,v}}
    class TodaysLink
      # 内部のネットワークからのリンクは表示しない
      LOCAL_URL = %r{\Ahttps?://(?:localhost|127\.0\.0\.1|10\.\d+\.\d+\.\d+|192\.168\.\d+\.\d+|
                     172\.(?:1[6-9]|2\d|3[01])\.\d+\.\d+)(?:[:/]|\z)}x

      def paragraph(wiki, max = nil, way = nil)
        way, max = max, nil if %w[v V h H].include?(max)
        file = "#{wiki.config('log_dir')}/#{wiki.config('access_log_file')}"
        return '' unless File.exist?(file)

        links = count_referers(wiki, file)
        links = links.first(max.to_i) if max.to_i.positive?
        way.to_s.casecmp?('v') ? vertical(links) : horizontal(links)
      end

      private

      # [URL, 回数] を回数の多い順に並べたもの
      def count_referers(wiki, file)
        today = Time.now.strftime('%Y/%m/%d')
        own   = wiki.get_cgi.url.sub(/\Ahttps?/, '')
        count = Hash.new(0)
        File.foreach(file, mode: 'rb') do |line|
          _page, date, _time, _ip, url = line.chomp.split(' ')
          next unless date == today && url&.match?(%r{\Ahttps?://}n)

          url = Util.to_utf8(url)
          count[url] += 1 unless url.sub(/\Ahttps?/, '').start_with?(own) || url.match?(LOCAL_URL)
        end
        count.each_with_index.sort_by { |(_, number), index| [-number, index] }.map(&:first)
      end

      def vertical(links)
        items = links.map do |url, number|
          label = Util.guess_utf8(Util.to_euc(url).gsub(/%([A-Fa-f0-9]{2})/n) { $1.hex.chr })
          "<li><a href=\"#{Util.escape_html(url)}\">#{Util.escape_html(label)}</a>(#{number})</li>\n"
        end
        "<ul>\n#{items.join}</ul>\n"
      end

      def horizontal(links)
        "[#{links.map { |url, number| "<a href=\"#{Util.escape_html(url)}\">#{number}</a>" }.join('|')}]"
      end
    end
  end
end
