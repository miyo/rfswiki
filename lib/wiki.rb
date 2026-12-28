# frozen_string_literal: true

require 'fileutils'
require_relative 'util'
require_relative 'cgi2'
require_relative 'html_template'
require_relative 'wiki/default_storage'
require_relative 'wiki/inter_wiki'
require_relative 'wiki/keyword'
require_relative 'wiki/html_parser'

################################################################################
#
# Wiki API（Wiki.pmからの移植）
#
# 設定やメニュー、ログイン情報などのHashのキーは、すべて文字列。
#
################################################################################
class Wiki
  VERSION = '0.0.1'
  DEBUG   = false

  # process_wikiの入れ子の上限（ページの相互インクルードによる無限ループの防止）
  MAX_PARSE_DEPTH = 50

  # ハンドラを実行できるユーザ
  PERMIT_ADMIN = 0
  PERMIT_ALL   = 1
  PERMIT_USER  = 2

  # プラグインの呼び出し1回分の情報。
  # postは書式より後ろの文字列、errorは書式が不正な場合のメッセージ
  PluginCall = Struct.new(:command, :args, :post, :error, keyword_init: true)

  attr_reader :menu, :head_info, :storage, :config_cache, :plugins

  def initialize(setup_file = 'setup.dat')
    @config_cache = {}
    @config = Util.load_config_hash(nil, setup_file)
    raise "setup file #{setup_file} not found" if @config.empty?

    @config['plugin_dir'] ||= '.'
    @config['frontpage']  ||= 'FrontPage'
    ENV['TZ'] = @config['time_zone'] unless @config['time_zone'].to_s.empty?

    @cgi              = CGI2.new(@config['post_max'])
    @title            = ''
    @menu             = []
    @admin_menu       = []
    @head_info        = []
    @users            = []
    @handlers         = {} # action => { 'class', 'permission' }
    @hooks            = Hash.new { |hash, name| hash[name] = [] }
    @plugins          = {} # プラグイン名 => { 'class', 'type', 'format' }
    @editform_plugins = []
    @formats          = {}
    @installed        = []
    @instances        = {}
    @parsers          = []
    @parse_depth      = 0
    @storage          = create_storage
  end

  #=============================================================================
  # 設定
  #=============================================================================

  def config(name)
    @config[name]
  end

  def set_config(name, value)
    @config[name] = value
  end

  def get_cgi
    @cgi
  end

  #=============================================================================
  # ユーザ
  #=============================================================================

  # ユーザを追加する（保存はされない）。typeは0が管理者、1が一般ユーザ。
  def add_user(id, pass, type)
    @users << { 'id' => id, 'pass' => pass, 'type' => type }
  end

  def user_exists(id)
    @users.any? { |user| user['id'] == id }
  end

  # ログイン情報（id、type、pathを持つHash）。ログインしていなければnil。
  def get_login_info
    return @login_info if defined?(@login_info)

    @login_info = load_login_info
  end

  # IDと暗号化済みのパスワードが正しければユーザの情報を、そうでなければnilを返す
  def login_check(id, pass)
    user = @users.find { |item| item['id'] == id && item['pass'] == pass }
    user&.merge('path' => @cgi.path_info)
  end

  #=============================================================================
  # プラグインの登録
  #
  # クラスは "Plugin::Core::ShowPage" のような名前で指定する。
  # この場合、plugin_dirのplugin/core/show_page.rbが必要になった時点で読み込まれる。
  #=============================================================================

  # プラグインをインストールする。例えばcoreの場合はPlugin::Core::Install.install
  # を呼び出す。戻り値はエラーメッセージのHTML（正常終了なら空文字列）。
  def install_plugin(plugin)
    unless plugin.match?(/\A\w+\z/)
      return plugin_error("#{plugin}プラグインは不正なプラグインです。")
    end

    load_class("Plugin::#{plugin[0].upcase}#{plugin[1..]}::Install").install(self)
    @installed << plugin
    ''
  rescue StandardError, ScriptError => e
    plugin_error("#{plugin}プラグインがインストールできません。#{e.message}")
  end

  def is_installed(plugin)
    @installed.include?(plugin)
  end

  # アクションハンドラ（actionパラメータに応じてdo_action(wiki)を呼び出す）
  def add_handler(action, class_name)
    set_handler(action, class_name, PERMIT_ALL)
  end

  # ログインユーザ用のアクションハンドラ
  def add_user_handler(action, class_name)
    set_handler(action, class_name, PERMIT_USER)
  end

  # 管理者用のアクションハンドラ
  def add_admin_handler(action, class_name)
    set_handler(action, class_name, PERMIT_ADMIN)
  end

  # インラインプラグイン（inline(wiki, *引数)を呼び出す）。
  # formatは出力の形式で、'HTML'または'WIKI'
  def add_inline_plugin(name, class_name, format = nil)
    set_plugin(name, class_name, 'inline', format)
  end

  # パラグラフプラグイン（paragraph(wiki, *引数)を呼び出す）
  def add_paragraph_plugin(name, class_name, format = nil)
    set_plugin(name, class_name, 'paragraph', format)
  end

  # ブロックプラグイン（block(wiki, 本文, *引数)を呼び出す）
  def add_block_plugin(name, class_name, format = nil)
    set_plugin(name, class_name, 'block', format)
  end

  # プラグインの情報（class、type、formatを持つHash。なければnil）
  def get_plugin_info(name)
    @plugins[name]
  end

  # 編集フォームプラグイン（editform(wiki)を呼び出す）。weightが大きいほど上に表示する
  def add_editform_plugin(class_name, weight)
    @editform_plugins << { 'class' => class_name, 'weight' => weight }
  end

  def get_editform_plugin
    sort_by_weight(@editform_plugins).map do |plugin|
      "#{get_plugin_instance(plugin['class']).editform(self)}\n"
    end.join
  end

  # フォーマットプラグイン（ほかのWikiの文法との相互変換を行う）
  def add_format_plugin(name, class_name)
    @formats[name] = class_name
  end

  def add_hook(name, class_name)
    @hooks[name] << class_name
  end

  # 登録されているフックプラグインのhook(wiki, name, *args)を呼び出す
  def do_hook(name, *args)
    return unless @hooks.key?(name)

    @hooks[name].each { |class_name| get_plugin_instance(class_name).hook(self, name, *args) }
  end

  #=============================================================================
  # メニューとヘッダ
  #=============================================================================

  # メニューに項目を追加する。同じ名前の項目がある場合はURLだけを変更する。
  # weightが大きいほど左に表示し、nofollowが真なら検索エンジンに巡回させない。
  def add_menu(name, href, weight = nil, nofollow = nil)
    item = @menu.find { |menu| menu['name'] == name }
    if item
      item['href'] = href
    else
      @menu << { 'name' => name, 'href' => href, 'weight' => weight, 'nofollow' => nofollow }
    end
  end

  # 管理者用のメニュー
  def add_admin_menu(label, url, weight, desc)
    @admin_menu << { 'label' => label, 'url' => url, 'weight' => weight, 'desc' => desc, 'type' => 0 }
  end

  # ログインユーザ用のメニュー（管理者にも表示される）
  def add_user_menu(label, url, weight, desc)
    @admin_menu << { 'label' => label, 'url' => url, 'weight' => weight, 'desc' => desc, 'type' => 1 }
  end

  def get_admin_menu
    sort_by_weight(@admin_menu)
  end

  # headタグの中に出力する情報を追加する
  def add_head_info(info)
    @head_info << info
  end

  # ページのタイトルを設定する。編集画面など、検索エンジンに登録させない画面では
  # editにtrueを指定する。
  def set_title(title, edit = false)
    @title = title
    @edit  = true if edit
  end

  def get_title
    @title
  end

  #=============================================================================
  # アクションとプラグインの実行
  #=============================================================================

  # アクションハンドラを実行し、表示する内容のHTMLを返す
  def call_handler(action)
    handler = @handlers[action.to_s]
    object  = handler && get_plugin_instance(handler['class'])
    return error(400, '不正なアクションです。') if object.nil?
    return object.do_action(self).to_s if handler['permission'] == PERMIT_ALL

    login = get_login_info
    return error(403, 'ログインしていません。') if login.nil?
    if handler['permission'] == PERMIT_ADMIN && !login['type'].to_i.zero?
      return error(403, '管理者権限が必要です。')
    end

    "#{object.do_action(self)}<div class=\"comment\">" \
      "<a href=\"#{create_url('action' => 'LOGIN')}\">メニューに戻る</a></div>"
  end

  # アクションハンドラからエラーを報告する。戻り値は表示する内容のHTML。
  #   wiki.error(メッセージ) または wiki.error(HTTPステータスコード, メッセージ)
  def error(status, message = nil)
    if message.nil?
      message = status
    elsif !@status_printed
      $stdout.print "Status: #{status}\n"
      @status_printed = true
    end
    set_title('エラー')
    @cgi.set_param('action', 'ERROR')
    "<div class=\"error\">#{Util.escape_html(message)}</div>"
  end

  # Wikiフォーマットの文字列をHTMLに変換する。mainはページの本文の場合にtrue。
  def process_wiki(source, main = false)
    if @parse_depth >= MAX_PARSE_DEPTH
      return error('Wiki#process_wikiの呼び出し回数が上限を越えました。')
    end

    @parse_depth += 1
    begin
      parser = HTMLParser.new(self, main)
      parser.parse(source)
      parser.html
    ensure
      @parse_depth -= 1
    end
  end

  # インライン、パラグラフ、ブロックの各プラグインを呼び出す（パーサから使用）
  def process_plugin(call, parser)
    return "<font class=\"error\">#{call.error}</font>" unless call.error.to_s.empty?

    info   = get_plugin_info(call.command)
    object = info && get_plugin_instance(info['class'])
    if object.nil?
      return "<font class=\"error\">#{Util.escape_html(call.command)}プラグインは存在しません。</font>"
    end

    type = info['type']
    return call_plugin(object, type, call.args) unless info['format'] == 'WIKI'

    # プラグインから、呼び出し元のパーサを使えるようにする（get_current_parser）
    @parsers.push(parser)
    begin
      result = call_plugin(object, type, call.args)
      return parser.parse_line(result) if type == 'inline'

      parser.parse(result)
      nil
    ensure
      @parsers.pop
    end
  end

  # WIKI形式のプラグインの実行中に、呼び出し元のパーサを取得する
  def get_current_parser
    @parsers.last
  end

  # プラグインのインスタンス（クラスが存在しなければnil）
  def get_plugin_instance(class_name)
    return if class_name.to_s.empty?

    @instances[class_name] ||= load_class(class_name).new
  rescue LoadError => e
    warn "#{class_name}: #{e.message}"
    nil
  end

  # プラグインの書式（{{より後ろの文字列）を解析し、PluginCallを返す。
  # ブロックプラグイン以外で}}がない場合はnilを返す。
  def parse_inline_plugin(text)
    command, *rest = text.split(/ /)
    rest = Util.trim(rest.join(' '))
    if command && (position = command.index('}}'))
      return PluginCall.new(command: command[0...position], args: [],
                            post: "#{command[(position + 2)..]} #{rest}")
    end

    args, post, closed, error = parse_plugin_args(rest)
    return PluginCall.new(error: error) if error

    unless closed
      info = get_plugin_info(command)
      return if info && info['type'] != 'block'
    end
    PluginCall.new(command: command, args: args, post: post)
  end

  # インストールされているフォーマットプラグインの名前の一覧
  def get_format_names
    @formats.empty? ? ['FSWiki'] : @formats.keys.sort
  end

  # 指定された文法のソースをFSWikiの文法に変換する。inlineが真なら行の中の書式だけを変換
  def convert_to_fswiki(source, type, inline = false)
    convert_format(source, type, inline ? :convert_to_fswiki_line : :convert_to_fswiki)
  end

  # FSWikiの文法のソースを指定された文法に変換する
  def convert_from_fswiki(source, type, inline = false)
    convert_format(source, type, inline ? :convert_from_fswiki_line : :convert_from_fswiki)
  end

  # 編集に使用する文法の名前。fromに'config'を指定するとCookieの設定を無視する。
  def get_edit_format(from = nil)
    return 'FSWiki' unless is_installed('format')

    format = Util.load_config_hash(self, config('config_file'))['site_wiki_format'].to_s
    cookie = from == 'config' ? '' : @cgi.cookie('edit_format').to_s
    format = cookie unless cookie.empty?
    format.empty? ? 'FSWiki' : format
  end

  # パーサが使用するInterWikiNameとキーワード（1リクエストの間は使い回す）
  def interwiki
    @interwiki ||= InterWiki.new(self)
  end

  def keyword
    @keyword ||= Keyword.new(self, interwiki)
  end

  #=============================================================================
  # 凍結と参照権限
  #
  # ページ名は、以下のメソッドとget_page、page_existsでは「子Wikiのパス:ページ名」
  # の形式でも指定できる（変更するメソッドを除く）。
  #=============================================================================

  def freeze_page(page)
    @storage.freeze_page(page)
  end

  def un_freeze_page(page)
    @storage.un_freeze_page(page)
  end

  def get_freeze_list
    @storage.get_freeze_list
  end

  def is_freeze(page)
    page, path = split_path(page)
    @storage.is_freeze(page, path)
  end

  # 現在のユーザがページを編集できるかどうか
  def can_modify_page(page)
    login = get_login_info
    admin = !login.nil? && login['type'].to_i.zero?
    case config('accept_edit').to_i
    when 0 then return false if login.nil?
    when 2 then return false unless admin
    end
    return false if is_freeze(page) && !admin

    can_show(page)
  end

  # ページの参照レベル（0: 全員、1: ログインユーザ、2: 管理者）を設定する。
  # nilを指定すると設定を削除する。
  def set_page_level(page, level = nil)
    @storage.set_page_level(page, level)
    return if level.nil?

    if get_page_level(page) != level.to_i
      raise "ページ '#{page}' の参照権限レベルを '#{level}' に変更しようとしましたが失敗しました。"
    end

    @can_show_max = nil
    do_hook('change_page_level', page, level.to_i)
  end

  # ページの参照レベル。ページ名を省略すると全ページ分をHashで返す。
  def get_page_level(page = nil)
    return @storage.get_page_level(nil) if page.nil?

    page, path = split_path(page)
    @storage.get_page_level(page, path)
  end

  # 現在のユーザが参照できるレベルの上限（どのページも参照できない場合は-1）
  def get_can_show_max
    @can_show_max ||= begin
      login = get_login_info
      level = if login.nil? then 0
              elsif login['type'].to_i.zero? then 2
              else 1
              end
      level >= config('accept_show').to_i ? level : -1
    end
  end

  # 現在のユーザがページを参照できるかどうか
  def can_show(page)
    !page.nil? && get_page_level(page) <= get_can_show_max
  end

  #=============================================================================
  # ページ
  #=============================================================================

  # ページ名の一覧（引数はDefaultStorage#get_page_listを参照）
  def get_page_list(**options)
    @storage.get_page_list(**options)
  end

  # ファイルの更新日時（エポック秒）
  def get_last_modified(page)
    @storage.get_last_modified(page)
  end

  # 更新日時（「タイムスタンプを更新しない」で保存した場合は変わらない）
  def get_last_modified2(page)
    @storage.get_last_modified2(page)
  end

  # ページのソース。formatを指定するとその文法に変換する。
  def get_page(page, format = nil)
    page, path = split_path(page)
    return '' unless valid_path?(path)

    content = @storage.get_page(page, path)
    ['', 'FSWiki'].include?(format.to_s) ? content : convert_from_fswiki(content, format)
  end

  # バックアップの内容。世代は古いものから順に0～で、省略すると最新。
  def get_backup(page, generation = nil)
    @storage.get_backup(page, generation)
  end

  # ページを保存する。内容が空の場合は削除する。内容はFSWikiの文法であること。
  # sageに1を指定すると更新日時を変えない。
  def save_page(page, content, sage = nil)
    raise 'ページ名に使用できない文字が含まれています。' unless Util.check_pagename(page)

    # save_beforeフックはパラメータを書き換えて保存内容を変更できる
    @cgi.set_param('page', page)
    @cgi.set_param('content', content)
    do_hook('save_before')
    content = @cgi.param('content').to_s

    return unless @storage.save_page(page, content, sage)

    @interwiki = @keyword = nil # 自動リンクの対象が変わった可能性がある
    do_hook(content.empty? ? 'delete' : 'save_after')
  end

  def page_exists(page)
    page, path = split_path(page)
    valid_path?(path) && @storage.page_exists(page, path)
  end

  #=============================================================================
  # URLとリダイレクト
  #=============================================================================

  def create_page_url(page)
    create_url('page' => page)
  end

  # HTMLに埋め込むためのURL（&は&amp;になる）
  def create_url(params = {})
    query = params.map { |key, value| "#{Util.url_encode(key)}=#{Util.url_encode(value)}" }
    query.empty? ? config('script_name') : "#{config('script_name')}?#{query.join('&amp;')}"
  end

  # ページにリダイレクトする。partは見出しの番号。呼び出し元には戻らない。
  def redirect(page, part = nil)
    url = create_page_url(page)
    url += "#p#{Util.url_encode(part)}" unless part.to_s.empty?
    redirect_url(url)
  end

  # URL（create_urlの戻り値）にリダイレクトする。呼び出し元には戻らない。
  def redirect_url(url)
    if config('redirect').to_i == 1
      param = url.split('?', 2)[1]
      url   = @cgi.url(path_info: true)
      url  += "?#{param.gsub('&amp;', '&')}" if param
      $stdout.print "Location: #{url}\n\n"
    else
      template = HTMLTemplate.new("#{config('tmpl_dir')}/redirect.tmpl")
      template.param('URL' => url)
      $stdout.print "Content-Type: text/html;charset=EUC-JP\n\n"
      $stdout.print Util.to_euc(template.output)
    end
    exit
  end

  #=============================================================================
  # WikiFarm
  #=============================================================================

  def farm_is_enable
    Util.load_config_hash(self, config('farmconf_file'))['usefarm'].to_i == 1
  end

  # 子Wikiを作成する。idとpassは子Wikiの管理者のもの。すでに存在する場合は何もしない。
  def create_wiki(child, id, pass)
    raise "Wikiの名前が不正です: #{child}" unless valid_wiki_name?(child)
    return if wiki_exists(child)

    begin
      farm_dirs.each { |dir| FileUtils.mkdir_p("#{dir}/#{child}") }
      copy_farm_config(child, id, pass)
      copy_farm_template(child)
      do_hook('create_wiki')
    rescue StandardError => e
      remove_wiki("/#{child}") rescue nil
      raise "#{child}の作成に失敗しました。発生したエラーは以下のとおりです。\n\n#{e.message}"
    end
  end

  # 子Wikiを削除する。pathは「/子Wiki/孫Wiki」の形式。
  def remove_wiki(path)
    # 誤ってルートのWikiなどを削除しないように確認する
    unless path.to_s.start_with?('/') && valid_wiki_name?(path[1..])
      raise "Wikiのパスが不正です: #{path}"
    end

    farm_dirs.each { |dir| FileUtils.rm_r(dir + path) if File.exist?(dir + path) }
    @cgi.set_param('path', path)
    do_hook('remove_wiki')
  end

  def wiki_exists(child)
    valid_wiki_name?(child) && File.directory?("#{config('data_dir')}/#{child}")
  end

  # 子Wikiの一覧。孫Wikiは、親の直後に配列として格納される（例: ['a', ['a1'], 'b']）。
  def get_wiki_list
    farm_is_enable ? search_child(config('config_dir')) : []
  end

  # 終了前の処理
  def process_before_exit
    do_hook('finalize')
    @cgi.finalize
    @storage.finalize
  end

  private

  def create_storage
    name = @config['storage'].to_s
    name = 'Wiki::DefaultStorage' if name.empty?
    require_relative Util.get_module_file(name) unless Object.const_defined?(name)
    Object.const_get(name).new(self)
  end

  def load_login_info
    session = @cgi.get_session(self)
    return if session.nil?

    id   = session.param('wiki_id').to_s
    type = session.param('wiki_type').to_s
    path = session.param('wiki_path').to_s
    return if id.empty? || type.empty?

    # 子Wikiでのログインは、その子Wikiより下でのみ有効
    path_info = @cgi.path_info
    return unless path.empty? || path_info == path || path_info.start_with?("#{path}/")

    { 'id' => id, 'type' => type, 'path' => path }
  end

  def set_handler(action, class_name, permission)
    @handlers[action] = { 'class' => class_name, 'permission' => permission }
  end

  def set_plugin(name, class_name, type, format)
    format = format.to_s.empty? ? 'HTML' : format.upcase
    @plugins[name] = { 'class' => class_name, 'type' => type, 'format' => format }
  end

  # weightの大きい順に並べる。同じ場合は登録順を保つ
  def sort_by_weight(items)
    items.each_with_index.sort_by { |item, index| [-item['weight'].to_i, index] }.map(&:first)
  end

  def plugin_error(message)
    "<div class=\"error\">#{Util.escape_html(message)}</div>"
  end

  def load_class(name)
    require File.expand_path(Util.get_module_file(name), config('plugin_dir'))
    Object.const_get(name)
  end

  # プラグインのメソッドを呼び出す。ページに書かれた引数の数は決まっていないので、
  # 多すぎる分は捨て、足りない分はnilを渡す。
  def call_plugin(object, method, args)
    kinds    = object.method(method).parameters.map(&:first)
    required = kinds.count(:req) - 1 # 先頭の引数はwiki
    maximum  = required + kinds.count(:opt)
    args     = args.first(maximum) unless kinds.include?(:rest)
    args    += [nil] * (required - args.size) if args.size < required
    object.public_send(method, self, *args)
  end

  def convert_format(source, type, method)
    object = get_plugin_instance(@formats[type])
    object ? object.public_send(method, source.gsub(/\r\n?/, "\n")) : source
  end

  # 引数の部分を解析し、[引数の配列, 残りの文字列, 閉じているか, エラー] を返す。
  # 引数はカンマ区切りで、"～"で囲むとカンマや}}を含めることができる。
  def parse_plugin_args(text)
    args   = []
    value  = +''
    state  = :plain # :plain, :quoted（"の中）, :after_quote（"の後）, :brace（}の直後）
    escape = false

    text.each_char.with_index do |char, index|
      if state != :quoted && char == ','
        value << '}' if state == :brace
        args << value
        value = +''
        state = :plain
      elsif state == :quoted && char == '\\'
        value << char if escape
        escape = !escape
      elsif state == :plain && char == '"'
        value.empty? ? state = :quoted : value << char
      elsif state == :quoted && char == '"'
        escape ? value << char : state = :after_quote
        escape = false
      elsif %i[plain after_quote].include?(state) && char == '}'
        state = :brace
      elsif state == :brace && char == '}'
        args << value unless value.empty?
        return [args, text[(index + 1)..], true, nil]
      elsif state == :brace
        value << '}' << char
        state = :plain
      elsif state == :after_quote
        return [nil, nil, false, 'インラインプラグインの構文が不正です。']
      else
        value << char
        escape = false
      end
    end

    args << value unless value.empty?
    [args, '', state == :brace, nil]
  end

  # 「子Wikiのパス:ページ名」を [ページ名, パス] に分割する（パスがなければnil）
  def split_path(page)
    match = /\A(.*?[^:]):([^:].*)\z/m.match(page.to_s)
    match ? [match[2], match[1]] : [page.to_s, nil]
  end

  # データディレクトリの外を参照できないよう、パスにドットは使えない
  def valid_path?(path)
    path.nil? || !path.include?('.')
  end

  def valid_wiki_name?(name)
    name.to_s.match?(%r{\A[A-Za-z0-9]+(/[A-Za-z0-9]+)*\z})
  end

  def farm_dirs
    %w[data_dir backup_dir config_dir log_dir].map { |name| config(name) }
  end

  def copy_farm_config(child, id, pass)
    dir = config('config_dir')
    %w[config_file usercss_file plugin_file mime_file].each do |name|
      FileUtils.cp("#{dir}/#{config(name)}", "#{dir}/#{child}/#{config(name)}")
    end
    Util.save_config_hash(self, "#{child}/#{config('userdat_file')}",
                          { id => "#{Util.md5(pass, id)}\t0" })
  end

  # templateという名前のWikiがあれば、そのページをコピーする
  def copy_farm_template(child)
    farm = Util.load_config_hash(self, config('farmconf_file'))
    return if farm['use_template'].to_i != 1 || child == 'template'

    # 設定に応じて、上の階層のtemplateも探す
    depth  = farm['search_parent'].to_i == 1 ? @cgi.path_info.count('/') : 0
    source = (0..depth).map { |count| "#{config('data_dir')}/#{'../' * count}template" }
                       .find { |dir| File.directory?(dir) }
    return if source.nil?

    FileUtils.cp(Dir.glob('*.wiki', base: source).map { |name| "#{source}/#{name}" },
                 "#{config('data_dir')}/#{child}")
  end

  def search_child(dir)
    names = Dir.children(dir).select { |name| File.directory?("#{dir}/#{name}") }.sort
    # 書き込み中の設定ファイルのロック（*.lock）は子Wikiではない
    names.select { |name| valid_wiki_name?(name) }.flat_map do |name|
      children = search_child("#{dir}/#{name}")
      children.empty? ? [name] : [name, children]
    end
  end
end
