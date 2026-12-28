# frozen_string_literal: true

module Plugin
  module Core
    # 子Wikiの一覧を表示するパラグラフプラグイン
    #
    #   {{wiki_list}}
    class WikiList
      # WikiFarmの設定（createまたはremove）で、現在のユーザに許可されているかどうか
      def self.permitted?(wiki, name)
        login = wiki.get_login_info
        case Util.load_config_hash(wiki, wiki.config('farmconf_file'))[name].to_i
        when 1 then !login.nil?
        when 2 then !login.nil? && login['type'].to_i.zero?
        else true
        end
      end

      def paragraph(wiki)
        config = Util.load_config_hash(wiki, wiki.config('farmconf_file'))
        tree(wiki, wiki.get_wiki_list, '', config['hide_template'].to_i == 1)
      end

      private

      # itemsでは、子を持つWikiの直後に、子の一覧が配列として格納されている
      def tree(wiki, items, path, hide_template)
        html = items.each_with_index.map do |item, index|
          next if item.is_a?(Array) || (hide_template && item == 'template')

          children = items[index + 1]
          subtree  = tree(wiki, children, "#{path}/#{item}", hide_template) if children.is_a?(Array)
          "<li>#{link(wiki, "#{path}/#{item}", item)}#{subtree}</li>\n"
        end.join
        html.empty? ? '' : "\n<ul>\n#{html}</ul>\n"
      end

      def link(wiki, path, name)
        html = "<a href=\"#{wiki.config('script_name')}#{path}\">#{name}</a>"
        return html unless WikiList.permitted?(wiki, 'remove')

        url = wiki.create_url('action' => 'REMOVE_WIKI', 'path' => path)
        "#{html} [<a href=\"#{url}\">削除</a>]"
      end
    end
  end
end
