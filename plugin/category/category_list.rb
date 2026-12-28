# frozen_string_literal: true

require_relative 'category_handler'

module Plugin
  module Category
    # カテゴリおよびカテゴリに属するページの一覧を表示します。
    #
    #   {{category_list}}
    #
    # 引数を指定するとそのカテゴリに属するページの一覧が表示されます。
    #
    #   {{category_list カテゴリ名}}
    class CategoryList
      def paragraph(wiki, category = nil)
        CategoryHandler.page_list(wiki, category)
      end
    end
  end
end
