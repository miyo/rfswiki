# frozen_string_literal: true

require 'digest/md5'

################################################################################
#
# FSWiki全体で使用されるユーティリティ関数群（fswiki/lib/Util.pmからの移植）
#
# プログラム内部の文字列はUTF-8、ファイルとURLはPerl版と互換のEUC-JPで扱う。
#
################################################################################
module Util
  # ロックが残っていた場合に、異常終了によるものとみなすまでの秒数
  LOCK_TIMEOUT = 60

  MAX_REDIRECTS = 7

  HTML_ESCAPES = { '&' => '&amp;', '"' => '&quot;', '<' => '&lt;', '>' => '&gt;' }.freeze

  CONFIG_UNESCAPES = { '\\\\' => '\\', '\\n' => "\n", '\\r' => "\r" }.freeze
  CONFIG_ESCAPES   = { '"' => '""', '\\' => '\\\\', "\n" => '\\n', "\r" => '\\r' }.freeze

  # EUC-JPの1文字（不正なバイトは1バイトずつ）
  EUC_CHAR = /\x8F[\xA1-\xFE]{2}|[\x8E\xA1-\xFE][\xA1-\xFE]|./mn

  module_function

  #=============================================================================
  # 文字コード変換
  #=============================================================================

  # UTF-8の文字列にする。文字コードが不明なバイト列は、UTF-8として正しければ
  # UTF-8、そうでなければEUC-JPとみなす。
  def to_utf8(str)
    str = str.to_s
    unless [Encoding::UTF_8, Encoding::US_ASCII, Encoding::BINARY].include?(str.encoding)
      return str.encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
    end

    utf8 = str.dup.force_encoding(Encoding::UTF_8)
    utf8.valid_encoding? ? utf8 : from_euc(str)
  end

  # 文字コードが不明なバイト列（添付されたテキストファイルなど）を推測してUTF-8にする
  def guess_utf8(bytes)
    bytes = bytes.b
    return bytes.encode(Encoding::UTF_8, Encoding::CP50221, invalid: :replace, undef: :replace) if bytes.match?(/\e[$(]/n)

    [Encoding::UTF_8, Encoding::CP51932, Encoding::Windows_31J].each do |encoding|
      text = bytes.dup.force_encoding(encoding)
      return text.encode(Encoding::UTF_8, undef: :replace) if text.valid_encoding?
    end
    from_euc(bytes)
  end

  # EUC-JPのバイト列にする。表現できない文字は、ブラウザがEUC-JPの
  # フォームから送信する場合と同じく数値文字参照にする。
  def to_euc(str)
    str = to_utf8(str)
    begin
      str.encode(Encoding::CP51932).b
    rescue Encoding::UndefinedConversionError
      str.each_char.map { |char| euc_char(char) }.join
    end
  end

  def euc_char(char)
    [Encoding::CP51932, Encoding::EUC_JP].each do |encoding|
      return char.encode(encoding).b
    rescue Encoding::UndefinedConversionError
      next
    end
    "&##{char.ord};".b
  end
  private_class_method :euc_char

  # EUC-JPのバイト列をUTF-8の文字列にする。
  def from_euc(bytes)
    bytes = bytes.b
    begin
      bytes.dup.force_encoding(Encoding::CP51932).encode(Encoding::UTF_8)
    rescue EncodingError
      bytes.scan(EUC_CHAR).map { |char| utf8_char(char) }.join
    end
  end

  def utf8_char(bytes)
    [Encoding::CP51932, Encoding::EUC_JP].each do |encoding|
      return bytes.dup.force_encoding(encoding).encode(Encoding::UTF_8)
    rescue EncodingError
      next
    end
    "\uFFFD"
  end
  private_class_method :utf8_char

  #=============================================================================
  # URL
  #=============================================================================

  # URLエンコード（EUC-JPのバイト列に対して行う）
  def url_encode(str)
    to_euc(str).gsub(/[^ 0-9A-Za-z]/n) { |byte| format('%%%02X', byte.ord) }
               .tr(' ', '+').force_encoding(Encoding::UTF_8)
  end

  # URLデコード
  def url_decode(str)
    from_euc(to_euc(str).tr('+', ' ').gsub(/%([A-Fa-f0-9]{2})/n) { $1.hex.chr })
  end

  # Cookieのpathに指定する文字列
  def cookie_path(wiki)
    ENV['REQUEST_URI'].to_s.sub(/\?.*/m, '').delete_suffix(wiki.config('script_name'))
  end

  #=============================================================================
  # 文字列
  #=============================================================================

  # ディレクトリ、ファイル名、拡張子を結合する
  def make_filename(dir, file, ext)
    "#{dir}/#{file}.#{ext}"
  end

  # HTMLエスケープ。10進の数値文字参照（&#12345;）はそのまま残すが、
  # 制御文字や < > & を表すものはエスケープする。
  def escape_html(str)
    to_utf8(str).gsub(/[&"<>]/, HTML_ESCAPES)
                .gsub(/&amp;#([0-9]{1,5});/, '&#\1;')
                .gsub(/&#(0*(?:0|9|10|13|38|60|62));/, '&amp;#\1;')
  end

  # 「yyyy年mm月dd日 hh時mi分ss秒」形式
  def format_date(time)
    Time.at(time.to_i).strftime('%Y年%m月%d日 %H時%M分%S秒')
  end

  # 両端の空白を切り落とす
  def trim(str)
    str.to_s.gsub(/\A\s+|\s+\z/, '')
  end

  # タグを削除して文字列のみにする
  def delete_tag(str)
    str.to_s.gsub(/<.+?>/m, '')
  end

  # ページ名として使用できるかどうか
  def check_pagename(name)
    name = name.to_s
    return false if name.match?(/\A\s*\z/)       # 空、空白のみ
    return false if name.match?(/[|\[\]]/)       # |[]
    return false if name.start_with?(':')        # コロンで始まる
    return false if name.match?(/[^:]:[^:]/)     # コロン単体での使用

    true
  end

  # 0以上の整数を表す文字列かどうか
  def check_numeric(str)
    str.to_s.match?(/\A[0-9]+\z/)
  end

  #=============================================================================
  # クライアントの判定
  #=============================================================================

  def handyphone?
    ENV['HTTP_USER_AGENT'].to_s.b.match?(
      %r{\A(?:DoCoMo|J-PHONE|Vodafone|SoftBank)/|UP\.Browser|\(DDIPOCKET;|\(WILLCOM;}n
    )
  end

  def smartphone?
    ENV['HTTP_USER_AGENT'].to_s.b.match?(/Android|iPhone/n)
  end

  #=============================================================================
  # 設定ファイル
  #
  # ファイル名はconfig_dirからの相対パス。wikiにnilを渡すとパスをそのまま使う。
  # 読み込んだ内容はwiki.config_cache（Hash）にキャッシュする。
  #=============================================================================

  # 設定ファイルをHashとして読み込む
  def load_config_hash(wiki, filename)
    load_config_text(wiki, filename).split("\n").each_with_object({}) do |line, hash|
      line = trim(line)
      next if line.start_with?('#')

      name, *values = "=#{line}".scan(/=\s*("[^"]*(?:""[^"]*)*"|[^=]*)/).map do |(part)|
        part.match?(/\A".*"\z/) ? part[1..-2].gsub('""', '"') : part
      end
      name = trim(unescape_config(name))
      hash[name] = trim(unescape_config(values.join('='))) unless name.empty?
    end
  end

  # 設定ファイルを文字列として読み込む（ファイルがなければ空文字列）
  def load_config_text(wiki, filename)
    path   = config_path(wiki, filename)
    cached = wiki && wiki.config_cache[path]
    return cached.dup if cached

    begin
      text = from_euc(File.binread(path)).gsub(/\r\n?/, "\n")
    rescue SystemCallError
      return +''
    end
    wiki.config_cache[path] = text.dup if wiki
    text
  end

  # Hashを設定ファイルに保存する
  def save_config_hash(wiki, filename, hash)
    save_config_text(wiki, filename, make_quoted_text(hash))
  end

  # 文字列を設定ファイルに保存する
  def save_config_text(wiki, filename, text)
    path = config_path(wiki, filename)
    with_lock(path) { write_config(wiki, path, text) }
  end

  # 設定ファイルの読み込みと書き込みを、同一のロック内で行う。
  # ブロックには現在の内容のHashを渡し、戻り値のHashを保存する。
  def sync_update_config(wiki, filename)
    path = config_path(wiki, filename)
    with_lock(path) do
      # ロックを待つ間に更新された可能性があるので、必ずファイルから読む
      wiki&.config_cache&.delete(path)
      write_config(wiki, path, make_quoted_text(yield(load_config_hash(wiki, filename))))
    end
  end

  def config_path(wiki, filename)
    wiki ? "#{wiki.config('config_dir')}/#{filename}" : filename
  end
  private_class_method :config_path

  # 書き込み途中のファイルが読まれないよう、一時ファイルに書いてから置き換える
  def write_config(wiki, path, text)
    text = text.gsub(/\r\n?/, "\n")
    File.binwrite("#{path}.tmp", to_euc(text))
    File.rename("#{path}.tmp", path)
    wiki.config_cache[path] = text if wiki
  end
  private_class_method :write_config

  def unescape_config(str)
    str.to_s.gsub(/\\[\\nr]/, CONFIG_UNESCAPES)
  end
  private_class_method :unescape_config

  def make_quoted_text(hash)
    escape = ->(value) { to_utf8(value).gsub(/["\\\n\r]/, CONFIG_ESCAPES) }
    hash.sort_by { |key, _| to_euc(key) }
        .map { |key, value| "\"#{escape.(key)}\"=\"#{escape.(value)}\"\n" }.join
  end
  private_class_method :make_quoted_text

  #=============================================================================
  # ファイルのロック
  #=============================================================================

  # ファイルをロックしてブロックを実行し、終了時に必ずロックを解除する
  def with_lock(path, retries = 5)
    file_lock(path, retries)
    begin
      yield
    ensure
      file_unlock(path)
    end
  end

  # ファイルをロックする。使用後は必ずfile_unlockを呼び出すこと。
  # retries回試してもロックできない場合は例外を発生させる。
  def file_lock(path, retries = 5)
    lock = "#{path}.lock"
    remove_stale_lock(lock)
    begin
      Dir.mkdir(lock)
    rescue Errno::EEXIST
      retries -= 1
      raise 'Lock is busy.' if retries <= 0

      sleep(1)
      retry
    rescue Errno::ENAMETOOLONG
      raise 'Lock is busy or long filename.'
    end
  end

  # ファイルのロックを解除する
  def file_unlock(path)
    Dir.rmdir("#{path}.lock")
  rescue SystemCallError
    nil
  end

  def remove_stale_lock(lock)
    Dir.rmdir(lock) if File.mtime(lock) < Time.now - LOCK_TIMEOUT
  rescue SystemCallError
    nil # ロックがない、またはほかのプロセスが先に解除した
  end
  private_class_method :remove_stale_lock

  #=============================================================================
  # プラグイン用
  #=============================================================================

  # インラインプラグインのエラーメッセージ
  def inline_error(message, type = nil)
    return "<<#{message}>>" if type.to_s.casecmp?('WIKI')

    "<span class=\"error\">#{escape_html(message)}</span>"
  end

  # パラグラフプラグインのエラーメッセージ
  def paragraph_error(message, type = nil)
    return "<<#{message}>>" if type.to_s.casecmp?('WIKI')

    "<p><span class=\"error\">#{escape_html(message)}</span></p>"
  end

  # クラス名からファイル名を求める
  # （例: Plugin::Core::ShowPage → plugin/core/show_page.rb）
  def get_module_file(name)
    path = name.split('::').map do |part|
      part.gsub(/([A-Z]+)([A-Z][a-z])/, '\1_\2').gsub(/([a-z0-9])([A-Z])/, '\1_\2').downcase
    end
    "#{path.join('/')}.rb"
  end

  #=============================================================================
  # 通信
  #=============================================================================

  # 管理者にメールを送信する。setup.datのsend_mail（sendmailのパス）または
  # smtp_serverを使い、送信手段か宛先が未設定なら何もしない。
  def send_mail(wiki, subject, content)
    sendmail = wiki.config('send_mail').to_s
    server   = wiki.config('smtp_server').to_s
    return if sendmail.empty? && server.empty?

    wiki.config('admin_mail').to_s.split(',').each do |to|
      to = trim(to)
      next if to.empty?

      mail = make_mail(to, subject, content)
      if sendmail.empty?
        send_by_smtp(server, to, mail)
      else
        send_by_command(sendmail, to, mail)
      end
    end
  end

  def make_mail(to, subject, content)
    <<~HEADER.b + to_jis(content)
      Subject: #{mime_encode(subject)}
      From: #{to}
      To: #{to}
      Date: #{Time.now.strftime('%a, %d %b %Y %H:%M:%S %z')}
      MIME-Version: 1.0
      Content-Transfer-Encoding: 7bit
      Content-Type: text/plain; charset="ISO-2022-JP"

    HEADER
  end
  private_class_method :make_mail

  def send_by_command(sendmail, to, mail)
    require 'shellwords'
    # シェルを通さないので、宛先に記号が含まれていてもコマンドとして解釈されない
    IO.popen([*Shellwords.split(sendmail), to], 'wb') { |io| io.write(mail) }
  end
  private_class_method :send_by_command

  def send_by_smtp(server, to, mail)
    require 'net/smtp'
    Net::SMTP.new(server, 25, tls_verify: false).start do |smtp|
      smtp.send_message(mail, to, to)
    end
  end
  private_class_method :send_by_smtp

  # ISO-2022-JPに変換する。表現できない文字は「?」にする。
  def to_jis(str)
    from_euc(to_euc(str)).encode(Encoding::CP50221, undef: :replace, replace: '?').b
  end
  private_class_method :to_jis

  # メールヘッダ用のMIMEエンコード（長い場合は折り返す）
  def mime_encode(str)
    str = to_utf8(str).gsub(/[\r\n]+/, ' ')
    return str if str.ascii_only?

    str.each_char.each_slice(16)
       .map { |chars| "=?ISO-2022-JP?B?#{[to_jis(chars.join)].pack('m0')}?=" }
       .join("\n ")
  end
  private_class_method :mime_encode

  # URLにGETリクエストを発行し、レスポンスのボディ（バイト列）を返す。
  # 接続できなかった場合はエラーメッセージを返す。
  def get_response(wiki, url)
    require 'net/http'
    uri = URI.parse(url)
    MAX_REDIRECTS.times do
      return "Unsupported URL: #{uri}" unless uri.is_a?(URI::HTTP)

      response = http_get(wiki, uri)
      location = response['Location']
      return response.body.to_s unless response.is_a?(Net::HTTPRedirection) && location

      uri = URI.join(uri, location)
    end
    'Too many redirects'
  rescue URI::Error, SystemCallError, SocketError, IOError, Timeout::Error,
         Net::ProtocolError, OpenSSL::SSL::SSLError => e
    "Can't get #{url}: #{e.message}"
  end

  def http_get(wiki, uri)
    # プロキシは原版と同じくhttpのみ。環境変数HTTP_PROXYはリクエストヘッダで
    # 偽装できるため、使われないよう未設定時もnilを明示する。
    host, port, user, pass = %w[proxy_host proxy_port proxy_user proxy_pass].map do |key|
      value = wiki.config(key).to_s
      value unless value.empty?
    end
    host = port = user = pass = nil unless uri.scheme == 'http' && host && port
    user = pass = nil unless user && pass

    http = Net::HTTP.new(uri.hostname, uri.port, host, port&.to_i, user, pass)
    http.use_ssl = uri.scheme == 'https'
    http.start { http.get(uri.request_uri) }
  end
  private_class_method :http_get

  # HTTPヘッダのContent-Disposition行（ヘッダの終わりの空行を含む）
  def make_content_disposition(filename, disposition)
    filename = to_utf8(filename).gsub(/[\r\n"]/, '_')
    encoded =
      case ENV['HTTP_USER_AGENT'].to_s.b
      when /MSIE|Trident|Edge/in
        filename.encode(Encoding::Windows_31J, undef: :replace, replace: '?').b
      when /Chrome|Firefox/in
        "=?utf-8?B?#{[filename].pack('m0')}?="
      else
        filename.b
      end
    "Content-Disposition: #{disposition};filename=\"".b + encoded + "\"\n\n"
  end

  #=============================================================================
  # その他
  #=============================================================================

  # パスワードの暗号化（accountをソルトとして使う）
  def md5(pass, account)
    Digest::MD5.hexdigest(to_euc(pass) + to_euc(account))
  end

  # デバッグログ（debug.log）の出力。Wiki::DEBUGがtrueの場合のみ
  def debug(message)
    return unless defined?(Wiki::DEBUG) && Wiki::DEBUG

    with_lock('debug.log') do
      File.binwrite('debug.log', "#{format_date(Time.now)} #{message}\n", mode: 'a')
    end
  end
end
