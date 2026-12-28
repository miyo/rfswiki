# frozen_string_literal: true

require_relative 'wiki_list'

module Plugin
  module Core
    # 子Wikiを作成するアクションハンドラ（WikiFarmを使用する設定の場合のみ有効）
    class CreateWikiHandler
      def do_action(wiki)
        child = wiki.get_cgi.param('child').to_s
        return top_page(wiki) unless wiki.get_cgi.submitted?('child')
        unless WikiList.permitted?(wiki, 'create')
          return wiki.error(403, 'Wikiの作成は許可されていません。')
        end

        id   = wiki.get_cgi.param('admin_id').to_s
        pass = wiki.get_cgi.param('admin_pass').to_s
        message = validate(wiki, child, id, pass)
        return wiki.error(400, message) if message

        wiki.create_wiki(child, id, pass)
        wiki.set_title("#{child}を作成しました")
        "<a href=\"#{wiki.config('script_name')}/#{child}\">#{child}</a>を作成しました。"
      end

      private

      # 入力に問題があればエラーメッセージを返す
      def validate(wiki, child, id, pass)
        if !alphanumeric?(child)       then "#{child}は不正な名称です。"
        elsif id.empty?                then '管理者IDを入力してください。'
        elsif pass.empty?              then '管理者パスワードを入力してください。'
        elsif !alphanumeric?(id)       then '管理者IDが不正です。'
        elsif !alphanumeric?(pass)     then '管理者パスワードが不正です。'
        elsif wiki.wiki_exists(child)  then "#{child}は既に存在します。"
        end
      end

      def alphanumeric?(str)
        str.match?(/\A[A-Za-z0-9]+\z/)
      end

      # 作成フォームと子Wikiの一覧
      def top_page(wiki)
        wiki.set_title('WikiFarm', true)
        list = WikiList.new.paragraph(wiki)
        message = if list.empty?
                    '現在このWiki配下にはWikiサイトはありません。'
                  else
                    '現在このWikiの配下には以下のWikiサイトが存在します。'
                  end
        "#{form(wiki) if WikiList.permitted?(wiki, 'create')}<h2>Wikiサイトの一覧</h2>\n<p>#{message}</p>#{list}"
      end

      def form(wiki)
        <<~HTML
          <h2>新規Wikiの作成</h2>
          <form method="post" action="#{wiki.create_url}">
            <h3>Wikiの名前</h3>
            <p>ここで設定したWiki名はURLに含まれますのでそのWikiの特徴を表した、できるだけ短い名前をつけることをオススメします。半角英数字しか使用できません。</p>
            <p>Wiki名：<input type="text" name="child" size="40"></p>
            <h3>管理者の情報</h3>
            <p>作成するWikiの管理者IDとパスワードを設定してください。半角英数字しか使用できません。</p>
            <p>ID：<input type="text" size="20" name="admin_id">
               Pass：<input type="password" size="20" name="admin_pass"></p>
            <input type="submit" value=" 作成 ">
            <input type="hidden" name="action" value="CREATE_WIKI">
          </form>
        HTML
      end
    end
  end
end
