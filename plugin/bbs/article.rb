# frozen_string_literal: true

require_relative '../../lib/posting'

module Plugin
  module Bbs
    # bbsとbbs2の、投稿フォームと投稿内容の共通処理
    module Article
      # 投稿フォームのoptionパラメータ => 記事の後ろに付けるコメントフォーム
      COMMENT_FORMS = {
        'no_comment'      => '',
        'reverse_comment' => "{{comment reverse}}\n"
      }.freeze

      module_function

      # 投稿フォームのHTML。fieldsはhiddenで送信するパラメータ。
      def form(wiki, option, fields)
        fields   = fields.merge('option' => option) if COMMENT_FORMS.key?(option)
        template = HTMLTemplate.new("#{wiki.config('tmpl_dir')}/bbs.tmpl")
        template.param('NAME' => Posting.default_name(wiki))
        inputs = fields.map do |name, value|
          "<input type=\"hidden\" name=\"#{name}\" value=\"#{Util.escape_html(value)}\">\n"
        end
        "<form method=\"post\" action=\"#{wiki.create_url}\">\n#{template.output}#{inputs.join}</form>"
      end

      # 投稿内容（FSWikiの文法）。本文が入力されていなければnilを返す。
      def read(wiki)
        cgi = wiki.get_cgi
        return if !cgi.submitted?('message') || Util.trim(cgi.param('message')).empty?

        name = Posting.line_param(wiki, 'name')
        Posting.remember_name(wiki, name) unless name.empty?
        subject = Posting.line_param(wiki, 'subject')
        {
          name:    Posting.to_fswiki(wiki, name.empty? ? '名無しさん' : name),
          subject: Posting.to_fswiki(wiki, subject.empty? ? '無題' : subject),
          message: Posting.to_fswiki(wiki, cgi.param('message').gsub(/\r\n?/, "\n"), inline: false),
          comment: COMMENT_FORMS.fetch(cgi.param('option'), "{{comment}}\n")
        }
      end

      # 記事のソース。titleは見出しに表示する件名（リンクにすることもできる）。
      def source(article, title = article[:subject])
        "!!#{title} - #{article[:name]} (#{Util.format_date(Time.now)})\n" \
          "#{article[:message]}\n#{article[:comment]}"
      end
    end
  end
end
