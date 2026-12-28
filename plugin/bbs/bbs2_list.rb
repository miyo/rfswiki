# frozen_string_literal: true

require_relative '../../lib/posting'

module Plugin
  module Bbs
    # bbs2プラグインから投稿された記事の一覧を表示します。
    #
    #   {{bbs2list 掲示板の名前,表示件数}}
    #
    # 表示件数を省略すると10件ずつ表示されます。
    # また、オプションで各記事のタイトルのみ表示することや、
    # 更新順に表示することもできます。
    #
    #   {{bbs2list 掲示板の名前,表示件数,title}}
    #
    # この場合も表示件数を省略することができます。省略すると10件ずつ表示します。
    #
    #   {{bbs2list 掲示板の名前,title}}
    #
    # recentは、記事を更新順に表示します。（スレッド・フロート形式）
    # titleとrecentはどちらを先に指定しても良いです。
    # この2つのオプションはそれぞれ独立に作用します。
    #
    #   {{bbs2list 掲示板の名前,表示件数,recent,title}}
    #   {{bbs2list 掲示板の名前,title,recent}}
    class BBS2List
      def paragraph(wiki, name = nil, *options)
        return Util.paragraph_error('掲示板の名前が指定されていません。', 'WIKI') if name.to_s.empty?

        options = options.map { |option| Util.trim(option).downcase }
        limit   = Util.check_numeric(options.first) ? options.first.to_i : 10
        limit   = 10 if limit.zero?
        current = wiki.get_cgi.param('cnt').to_i # 何番目のページを表示するか（0～）
        current = 0 if current.negative?

        articles = articles(wiki, name, options)
        items    = articles[current * limit, limit].to_a.map { |article| "#{article}\n" }
        "#{items.join}\n[ #{page_links(wiki, articles.size, limit, current)}]\n"
      end

      private

      # 記事ごとのソース（表示する順）
      def articles(wiki, name, options)
        pages = Posting.numbered_pages(wiki, "BBS-#{name}/", permit: 'show')
        pages = if options.include?('recent')
                  pages.sort_by { |page, number| [-wiki.get_last_modified2(page).to_i, -number] }
                else
                  pages.sort_by { |_, number| -number }
                end
        return pages.map { |page, _| "{{include #{page}}}" } unless options.include?('title')

        pages.filter_map do |page, _|
          title = wiki.get_page(page)[/^!!(.*)$/, 1]
          "*#{title}" if title
        end
      end

      def page_links(wiki, total, limit, current)
        page = wiki.get_cgi.param('page')
        (total.to_f / limit).ceil.times.map do |index|
          next "#{index + 1} " if index == current

          "[#{index + 1}|#{wiki.create_url('page' => page, 'cnt' => index)}] "
        end.join
      end
    end
  end
end
