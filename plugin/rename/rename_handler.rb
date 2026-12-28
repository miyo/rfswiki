# frozen_string_literal: true

module Plugin
  module Rename
    # ページ名の変更とページのコピーを行うアクションハンドラ
    #
    # 処理の前にrenameフックを呼び出す。
    class RenameHandler
      def do_action(wiki)
        cgi      = wiki.get_cgi
        page     = cgi.param('page').to_s
        new_page = Util.trim(cgi.param('newpage'))
        type     = cgi.param('do')

        status, message = input_error(wiki, page, new_page, type)
        return wiki.error(status, message) if status

        cgi.set_param('newpage', new_page)
        wiki.do_hook('rename')
        copy(wiki, page, new_page)
        case type
        when 'move'   then wiki.save_page(page, '')
        when 'movewm' then wiki.save_page(page, "[[#{new_page}]]に移動しました。")
        end

        result = type == 'copy' ? 'コピー' : 'リネーム'
        wiki.set_title("#{page}を#{result}しました")
        "#{Util.escape_html(page)}を#{result}しました。"
      end

      private

      # 実行できない場合に [ステータス, エラーメッセージ] を返す
      def input_error(wiki, page, new_page, type)
        cgi = wiki.get_cgi
        unless cgi.submitted?('execute_rename') && %w[move movewm copy].include?(type)
          return [400, 'パラメータが不正です。']
        end
        return [400, 'ページが指定されていません!!'] if new_page.empty?
        return [400, 'ページ名に使用できない文字が含まれています。'] unless Util.check_pagename(new_page)
        return [400, '同一のページが指定されています!!'] if new_page == page
        return [404, 'ページが存在しません。'] unless wiki.page_exists(page)
        unless wiki.can_modify_page(page) && wiki.can_modify_page(new_page)
          return [403, 'ページの編集は許可されていません。']
        end
        return [400, '既にリネーム先のページが存在します!!'] if wiki.page_exists(new_page)
        if cgi.param('lastmodified').to_i < wiki.get_last_modified(page)
          return [412, 'ページは既に別のユーザによって更新されています。']
        end
        return if type == 'copy' || page != wiki.config('frontpage')

        [403, "#{page}を移動することはできません。"]
      end

      # 参照を制限しているページの内容が公開されないよう、参照権限も引き継ぐ
      def copy(wiki, page, new_page)
        level = wiki.get_page_level(page)
        wiki.save_page(new_page, wiki.get_page(page))
        wiki.set_page_level(new_page, level) if wiki.get_page_level(new_page) != level
      end
    end
  end
end
