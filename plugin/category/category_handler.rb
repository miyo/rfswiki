# frozen_string_literal: true

require_relative 'category_cache'

module Plugin
  module Category
    # カテゴリに属するページの一覧を表示するアクションハンドラ
    class CategoryHandler
      # 一覧のHTML。カテゴリ名を省略するとすべてのカテゴリを表示する。
      def self.page_list(wiki, category = nil)
        cache = CategoryCache.load(wiki)
        return section(wiki, category, cache[category].to_a) unless category.to_s.empty?

        # 参照できるページがないカテゴリは、カテゴリ名も表示しない
        cache.sort_by { |name, _| Util.to_euc(name) }
             .select { |_, pages| pages.any? { |page| wiki.can_show(page) } }
             .map { |name, pages| section(wiki, name, pages) }.join
      end

      def self.section(wiki, name, pages)
        items = pages.select { |page| wiki.can_show(page) }.sort_by { |page| Util.to_euc(page) }.map do |page|
          "<li><a href=\"#{wiki.create_page_url(page)}\">#{Util.escape_html(page)}</a></li>\n"
        end
        "<h2>#{Util.escape_html(name)}</h2>\n<ul>\n#{items.join}</ul>\n"
      end
      private_class_method :section

      def do_action(wiki)
        category = wiki.get_cgi.param('category').to_s
        wiki.set_title(category.empty? ? 'カテゴリの一覧' : "カテゴリ:#{category}")
        self.class.page_list(wiki, category)
      end
    end
  end
end
