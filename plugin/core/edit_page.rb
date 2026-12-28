# frozen_string_literal: true

require_relative 'diff'

module Plugin
  module Core
    # ページを編集するアクションハンドラ
    class EditPage
      def do_action(wiki)
        cgi   = wiki.get_cgi
        page  = cgi.param('page').to_s
        artno = cgi.param('artno').to_s # パート編集の場合の見出しの番号

        return wiki.error(400, 'ページが指定されていません。') if page.empty?
        unless Util.check_pagename(page)
          return wiki.error(400, 'ページ名に使用できない文字が含まれています。')
        end
        return wiki.error(403, 'ページの編集は許可されていません。') unless wiki.can_modify_page(page)

        content = cgi.param('content').to_s
        mode    = %w[save diff preview].find { |name| cgi.submitted?(name) }
        if mode && too_large?(wiki, content)
          return wiki.error(400, 'ページが保存可能な最大サイズを超えています。')
        end

        time = wiki.get_last_modified(page)
        # 編集を始めた時点の更新日時（フォームに埋め込むので数値にしておく）
        form_time = cgi.param('lastmodified').to_s[/\A\d+\z/]

        case mode
        when 'save'
          if wiki.page_exists(page) && form_time.to_i != time
            # ほかのユーザが先に更新していた場合
            message = conflict_message(wiki, page, artno, content)
            content = source(wiki, page, artno)
          elsif page == wiki.config('frontpage') && save_source(wiki, page, artno, content).empty?
            message = "<b>#{Util.escape_html(page)}は削除することはできません。</b>\n"
          else
            return save(wiki, page, artno, content)
          end
        when 'diff'
          message = diff_message(wiki, page, artno, content)
          time    = form_time
        when 'preview'
          message = preview_message(wiki, page, artno, content)
          time    = form_time
        else
          content = initial_content(wiki, page, artno)
        end

        wiki.set_title("#{page}の編集", true)
        "#{message}#{form(wiki, page, artno, content, time)}#{wiki.get_editform_plugin}"
      end

      # ページの表示時に「編集」メニューを有効にするフック
      def hook(wiki, _name)
        page = wiki.get_cgi.param('page')
        return unless wiki.can_modify_page(page)

        wiki.add_menu('編集', wiki.create_url('action' => 'EDIT', 'page' => page))
      end

      private

      def too_large?(wiki, content)
        max = wiki.config('page_max').to_i
        max.positive? && Util.to_euc(content).bytesize > max
      end

      # 編集対象のソース（ユーザが編集に使う文法に変換したもの）
      def source(wiki, page, artno)
        text = wiki.get_page(page)
        text = read_by_part(text, artno.to_i) unless artno.empty?
        wiki.convert_from_fswiki(text, wiki.get_edit_format)
      end

      def initial_content(wiki, page, artno)
        return source(wiki, page, artno) if wiki.page_exists(page)

        template = wiki.get_cgi.param('template').to_s
        return '' if template.empty? || !wiki.can_show(template)

        wiki.convert_from_fswiki(wiki.get_page(template), wiki.get_edit_format)
      end

      #=====================================================================
      # 保存、差分の確認、プレビュー
      #=====================================================================

      # 保存するページ全体のソース（FSWikiの文法）
      def save_source(wiki, page, artno, content)
        text = wiki.convert_to_fswiki(content, wiki.get_edit_format)
        artno.empty? ? text : replace_part(wiki.get_page(page), text, artno.to_i)
      end

      def save(wiki, page, artno, content)
        wiki.save_page(page, save_source(wiki, page, artno, content), wiki.get_cgi.param('sage'))
        wiki.redirect(page, artno) unless content.empty?

        target = artno.empty? ? page : "#{page}のパート"
        wiki.set_title("#{target}を削除しました")
        "#{Util.escape_html(target)}を削除しました。"
      end

      def conflict_message(wiki, page, artno, content)
        '<p><span class="error">ページは既に別のユーザによって更新されています。' \
          '最新版との差分を確認して再度編集を行ってください。</span></p>' \
          "#{Diff.diff_html(wiki, source(wiki, page, artno), content.gsub(/\r\n?/, "\n"))}<br>"
      end

      def diff_message(wiki, page, artno, content)
        old = source(wiki, page, artno)
        new = content.gsub(/\r\n?/, "\n")
        return '<p class="error">差分はありません。</p>' if old == new

        "#{Diff.diff_html(wiki, new, old)}<br>"
      end

      def preview_message(wiki, page, artno, content)
        message = +'以下のプレビューを確認してよろしければ「保存」ボタンを押してください。<br>'
        if content.empty?
          message << if !artno.empty?
                       '<b>（ページ内容は空です。更新するとこのパートは削除されます。）</b>'
                     elsif page == wiki.config('frontpage')
                       "<b>（#{Util.escape_html(page)}は削除することはできません。）</b>"
                     else
                       '<b>（ページ内容は空です。更新するとこのページは削除されます。）</b>'
                     end
        end
        text = wiki.convert_to_fswiki(content, wiki.get_edit_format)
        message << '<br>' << wiki.process_wiki(text)
      end

      def form(wiki, page, artno, content, time)
        template = HTMLTemplate.new("#{wiki.config('tmpl_dir')}/editform.tmpl")
        template.param('SCRIPT_NAME'   => wiki.create_url,
                       'PAGE_NAME'     => page,
                       'CONTENT'       => content,
                       'LAST_MODIFIED' => time,
                       'ACTION'        => 'EDIT',
                       'EXISTS_PAGE'   => wiki.page_exists(page),
                       'SAGE'          => wiki.get_cgi.param('sage'))
        unless artno.empty?
          template.param('OPTIONAL_PARAMS' => [{ 'NAME' => 'artno', 'VALUE' => artno }])
        end
        template.output
      end

      #=====================================================================
      # パート編集
      #
      # パートは、見出しから次の同じレベル以上の見出しの直前まで。
      #=====================================================================

      # number番目（0～）のパートのソース
      def read_by_part(text, number)
        each_part_line(text, number).filter_map { |line, inside| "#{line}\n" if inside }.join
      end

      # number番目のパートをeditに置き換えたソース
      def replace_part(text, edit, number)
        edit    += "\n" unless edit.end_with?("\n") # 次のパートとつながらないようにする
        replaced = false
        each_part_line(text, number).map do |line, inside|
          next "#{line}\n" unless inside
          next '' if replaced

          replaced = true
          edit
        end.join
      end

      # 各行を [行, number番目のパートに含まれるかどうか] の配列にする
      def each_part_line(text, number)
        count  = 0
        inside = false
        level  = 0
        text.split("\n").map do |line|
          if (mark = line[/\A!{1,3}/])
            inside = false if inside && level <= mark.length
            if count == number
              inside = true
              level  = mark.length
            end
            count += 1
          end
          [line, inside]
        end
      end
    end
  end
end
