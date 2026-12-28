#!/usr/bin/env ruby
# frozen_string_literal: true

###############################################################################
#
# FreeStyleWiki フロントエンドCGIスクリプト（Ruby版）
#
# fswiki/wiki.cgi からの移植。内部の文字列はすべてUTF-8で扱い、
# 出力時にEUC-JP（携帯電話ではShift_JIS）へ変換する。
#
###############################################################################
Dir.chdir(__dir__)

#==============================================================================
# ライブラリの読み込み
#==============================================================================
require_relative 'lib/wiki'
require_relative 'lib/util'
require_relative 'lib/html_template'

FSWIKI_INCLUDE_TAG = /<!--\s*FSWIKI_INCLUDE\s+PAGE\s*=\s*"([^"]*)"\s*-->/

#==============================================================================
# Farmとして動作する場合の設定
#==============================================================================
def setup_farm(wiki, cgi)
  path_info = cgi.path_info.to_s
  return if path_info.empty?

  # Farmがあるか確認する
  unless path_info.match?(%r{\A(/[A-Za-z0-9]+)*/?\z}) &&
         File.directory?(wiki.config('data_dir') + path_info)
    raise 'Wikiが存在しません。'
  end

  # PATH_INFOの最後が/だったら/なしのURLに転送する
  wiki.redirect_url(cgi.url + path_info.chomp('/')) if path_info.end_with?('/')

  wiki.set_config('script_name', File.basename(path_info))
  %w[data_dir config_dir backup_dir log_dir].each do |name|
    wiki.set_config(name, wiki.config(name) + path_info)
  end

  theme_uri = wiki.config('theme_uri')
  return if theme_uri.match?(%r{\A(/|http:|https:|ftp:)})

  wiki.set_config('theme_uri', '../' * path_info.count('/') + theme_uri)
end

#==============================================================================
# config.datの設定を反映
#==============================================================================
def apply_config(wiki)
  config = Util.load_config_hash(wiki, wiki.config('config_file'))
  config.each { |key, value| wiki.set_config(key, value) }

  # 個別に設定が必要なものだけ上書き
  theme = config['theme']
  wiki.set_config('css', "#{wiki.config('theme_uri')}/#{theme}/#{theme}.css")

  site = config['site_tmpl_theme']
  base = "#{wiki.config('tmpl_dir')}/site/#{site}/#{site}"
  wiki.set_config('site_tmpl',            "#{base}.tmpl")
  wiki.set_config('site_handyphone_tmpl', "#{base}_handyphone.tmpl")
  wiki.set_config('site_smartphone_tmpl', "#{base}_smartphone.tmpl")

  config
end

#==============================================================================
# ユーザ情報の読み込み
#==============================================================================
def load_users(wiki)
  Util.load_config_hash(wiki, wiki.config('userdat_file')).each do |id, value|
    pass, type = value.split("\t")
    wiki.add_user(id, pass, type)
  end
end

#==============================================================================
# プラグインのインストールと初期化（戻り値はエラーメッセージのHTML）
#==============================================================================
def install_plugins(wiki)
  plugins = Util.load_config_text(wiki, wiki.config('plugin_file')).split("\n")
  errors  = plugins.sort.map { |plugin| wiki.install_plugin(plugin) }.join

  # プラグインごとの初期化処理を起動
  wiki.do_hook('initialize')
  errors
end

#==============================================================================
# ページのタイトルを決定
#==============================================================================
def page_title(wiki, cgi)
  title = Util.escape_html(wiki.get_title)
  if cgi.param('action').to_s.empty? &&
     wiki.page_exists(cgi.param('page')) && wiki.is_installed('search')
    url = wiki.create_url('action' => 'SEARCH', 'word' => wiki.get_title)
    "<a href=\"#{url}\">#{title}</a>"
  else
    title
  end
end

#==============================================================================
# ヘッダの生成
#==============================================================================
def render_header(wiki, top)
  # 優先度の高い順。優先度が同じ項目は登録順を保つ
  menu = wiki.menu.reject { |item| item['href'].to_s.empty? }
             .each_with_index
             .sort_by { |item, index| [-item['weight'].to_i, index] }
             .map(&:first)

  tmpl = HTMLTemplate.new("#{wiki.config('tmpl_dir')}/header.tmpl")
  tmpl.param('MENU' => menu, 'FRONT_PAGE' => top)
  tmpl.output
end

#==============================================================================
# フッタの生成
#==============================================================================
def render_footer(wiki, top)
  # コピーライトを表示するかどうか
  admin_name = wiki.config('admin_name').to_s
  admin_mail = wiki.config('admin_mail_pub').to_s
  admin_name = admin_mail if admin_name.empty?

  tmpl = HTMLTemplate.new("#{wiki.config('tmpl_dir')}/footer.tmpl")
  tmpl.param('ADMIN_NAME'    => admin_name,
             'ADMIN_MAIL'    => admin_mail,
             'OUT_COPYRIGHT' => !admin_name.empty?,
             'FRONT_PAGE'    => top,
             'VERSION'       => Wiki::VERSION,
             'RUBY_VERSION'  => RUBY_VERSION)
  tmpl.output
end

#==============================================================================
# テーマとユーザ定義スタイル、EXIST_PAGE_ページ名をセット（携帯電話以外）
#==============================================================================
def set_browser_params(wiki, config, template)
  usercss = Util.load_config_text(wiki, wiki.config('usercss_file'))

  # テーマが使用されていない場合は外部CSSを使う（どちらもなければ空）
  wiki.set_config('css', config['outer_css'].to_s) if config['theme'].to_s.empty?

  template.param('HAVE_USER_CSS' => !usercss.empty?,
                 'THEME_CSS'     => wiki.config('css'),
                 'USER_CSS'      => Util.escape_html(usercss),
                 'THEME_URI'     => wiki.config('theme_uri'))

  # スラッシュを含むページ名はセットしない
  wiki.get_page_list.each do |page|
    next if page.include?('/') || !wiki.can_show(page)

    template.param("EXIST_PAGE_#{page}" => true)
  end
end

#==============================================================================
# インクルード命令 <!--FSWIKI_INCLUDE PAGE="ページ名"--> の展開
#==============================================================================
def expand_includes(wiki, output)
  output = output.dup
  while (match = FSWIKI_INCLUDE_TAG.match(output))
    page = match[1]
    html = ''
    if wiki.page_exists(page) && wiki.can_show(page)
      html = wiki.process_wiki(wiki.get_page(page))
    end
    output[match.begin(0)...match.end(0)] = html
  end
  output
end

#==============================================================================
# ページ全体のHTMLを生成
#==============================================================================
def render_page(wiki, cgi, config, action, content)
  handyphone    = Util.handyphone?
  template_name = if handyphone then 'site_handyphone_tmpl'
                  elsif Util.smartphone? then 'site_smartphone_tmpl'
                  else 'site_tmpl'
                  end

  top    = cgi.param('page') == wiki.config('frontpage')
  title  = page_title(wiki, cgi)
  header = render_header(wiki, top)
  footer = render_footer(wiki, top)
  login  = wiki.get_login_info

  template = HTMLTemplate.new(wiki.config(template_name))
  template.param(
    'SITE_TITLE' => Util.escape_html("#{wiki.get_title} - #{wiki.config('site_title')}"),
    'MENU'       => header,
    'TITLE'      => title,
    'CONTENT'    => content,
    'FRONT_PAGE' => top,
    'FOOTER'     => footer,
    'EDIT_MODE'  => action,
    'CAN_SHOW'   => !action.empty? || wiki.can_show(cgi.param('page')),
    'HEAD_INFO'  => wiki.head_info.map { |info| "#{info}\n" }.join,
    'SITE_NAME'  => wiki.config('site_title'),
    'IS_ADMIN'   => !login.nil? && login['type'].to_i.zero?,
    'IS_LOGIN'   => !login.nil?
  )
  return template.output if handyphone

  set_browser_params(wiki, config, template)
  expand_includes(wiki, template.output)
end

#==============================================================================
# レスポンスの出力
#==============================================================================
def print_response(html)
  charset, encoding = Util.handyphone? ? %w[Shift_JIS Windows-31J] : %w[EUC-JP CP51932]

  print "Content-Type: text/html;charset=#{charset}\n"
  print "Pragma: no-cache\n"
  print "Cache-Control: no-cache\n\n"
  # 変換できない文字は数値文字参照にする
  print html.scrub.encode(encoding, fallback: ->(char) { "&##{char.ord};" })
end

def print_error(error)
  print "Content-Type: text/html;charset=UTF-8\n\n"
  print '<html><head><title>Software Error</title></head>'
  print "<body><h1>Software Error:</h1><p>#{Util.escape_html(error.message)}</p></body></html>"
end

#==============================================================================
# メイン処理
#==============================================================================
def main
  $stdout.binmode
  wiki = Wiki.new('setup.dat')
  cgi  = wiki.get_cgi

  begin
    # Session用ディレクトリはFarmでも共通に使用する
    if wiki.config('session_dir').to_s.empty?
      wiki.set_config('session_dir', wiki.config('log_dir'))
    end

    setup_farm(wiki, cgi)
    config = apply_config(wiki)

    # タイムアウトしているセッションを破棄
    cgi.remove_session(wiki)

    load_users(wiki)
    plugin_error = install_plugins(wiki)

    # アクションハンドラの呼び出し
    # （エラー時はハンドラがactionを書き換えるので、呼び出し前の値を控えておく）
    action  = cgi.param('action').to_s
    content = plugin_error + wiki.call_handler(action)

    print_response(render_page(wiki, cgi, config, action, content))
  rescue SystemExit
    # リダイレクトによる終了。後処理だけ行う
  rescue StandardError => e
    print_error(e)
  end

  wiki.process_before_exit
end

main if $PROGRAM_NAME == __FILE__
