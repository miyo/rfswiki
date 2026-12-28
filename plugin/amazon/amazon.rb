# frozen_string_literal: true

module Plugin
  module Amazon
    # 指定した書籍の書影をamazonから取得して表示し、amazonの書評ページへリンクをはります。
    #
    #   {{amazon asin[,comment]}}
    #
    # setup.dat に amazon_aid という定数を設定すると amazon のアソシエイトID つきでリンクがはられます。
    #
    # イメージが存在しないかどうか確認するためにamazonのサーバに接続します。
    # 確認した結果は1日の間保存します。
    #
    # comment 引数があたえられると、書影画像のかわりにその文字列からリンクをはります。
    class Amazon
      IMAGE_HOST    = 'https://images-na.ssl-images-amazon.com/images'
      IMAGE_URL     = "#{IMAGE_HOST}/P/%s.%s.MZZZZZZZ.jpg"
      NO_IMAGE      = "#{IMAGE_HOST}/G/09/icons/books/comingsoon_books.gif"
      MIN_SIZE      = 1024 # 書影がない場合は、これより小さい画像が返される
      CACHE_SECONDS = 24 * 60 * 60

      def inline(wiki, asin = nil, comment = nil)
        return Util.inline_error('ASINが不正です。') unless asin.to_s.match?(/\A[0-9A-Za-z]+\z/)

        label = Util.escape_html(comment.to_s.empty? ? asin : comment)
        label = "<img src=\"#{image_url(wiki, asin)}\" alt=\"#{label}\">" if comment.to_s.empty?
        "<span class=\"amazonb\"><a href=\"#{link(wiki, asin)}\">#{label}</a></span>"
      end

      private

      def link(wiki, asin)
        id = Util.url_encode(wiki.config('amazon_aid').to_s.strip)
        "https://www.amazon.co.jp/exec/obidos/ASIN/#{asin}#{"/#{id}/ref=nosim" unless id.empty?}"
      end

      # 書影のURL。amazon.cacheに「確認した日時<タブ>URL」を保存する。
      def image_url(wiki, asin)
        file = "#{wiki.config('log_dir')}/amazon.cache"
        time, url = Util.load_config_hash(nil, file)[asin].to_s.split("\t")
        return url if url && time.to_i > Time.now.to_i - CACHE_SECONDS

        url = %w[09 01].map { |number| format(IMAGE_URL, asin, number) }
                       .find { |item| Util.get_response(wiki, item).bytesize >= MIN_SIZE } || NO_IMAGE
        Util.sync_update_config(nil, file) { |cache| cache.merge(asin => "#{Time.now.to_i}\t#{url}") }
        url
      end
    end
  end
end
