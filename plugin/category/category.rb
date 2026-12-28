# frozen_string_literal: true

module Plugin
  module Category
    # ページのカテゴリを設定します。
    #
    #   {{category カテゴリ名１,カテゴリ名２}}
    #
    # １ページに複数のカテゴリを設定することもできます。
    #
    #   {{category カテゴリ名１}}
    #   {{category カテゴリ名２}}
    #
    # categoryプラグインを記述した位置にはカテゴリ[カテゴリ名]という形式の
    # アンカが出力され、押下するとそのカテゴリに属しているページの一覧が表示されます。
    # nolinkオプションを最後につけることでカテゴリ定義だけを行い、
    # アンカを出力しないようにすることもできます。
    #
    #   {{category カテゴリ名１,カテゴリ名２,nolink}}
    class Category
      def inline(wiki, *names)
        return Util.inline_error('カテゴリが設定されていません。') if names.first.to_s.empty?
        return '' if names.size > 1 && names.last == 'nolink'

        links = names.map do |name|
          "<a href=\"#{wiki.create_url('action' => 'CATEGORY', 'category' => name)}\">" \
            "#{Util.escape_html(name)}</a>"
        end
        "<span class=\"category\">[#{links.join(',')}]</span>"
      end
    end
  end
end
