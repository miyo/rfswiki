# frozen_string_literal: true

require 'cgi'
require 'json'
require 'securerandom'
require_relative 'util'

################################################################################
#
# リクエストのパラメータ、Cookie、セッションを扱うクラス（CGI2.pmからの移植）
#
################################################################################
class CGI2
  SESSION_COOKIE = 'CGISESSID'

  # post_max: POSTできる最大バイト数（空または負の値なら無制限）
  def initialize(post_max = nil)
    ENV['REQUEST_METHOD'] ||= 'GET'
    ENV['QUERY_STRING']   ||= ''
    limit = post_max.to_s.empty? ? -1 : post_max.to_i
    # 上限を超えた場合はパラメータがないものとして扱う（原版と同じ）
    ENV['CONTENT_LENGTH'] = '0' if limit >= 0 && ENV['CONTENT_LENGTH'].to_i > limit

    # 文字コードはこのクラスで変換するので、バイト列のまま受け取る
    @cgi     = ::CGI.new(accept_charset: 'BINARY')
    @uploads = {}
    @params  = {}
    @cgi.params.each { |name, values| store_params(decode(name), values) }
  end

  #=============================================================================
  # パラメータ
  #=============================================================================

  # パラメータの値（複数ある場合は最初の値、なければnil）。
  # アップロードされたファイルの場合はファイル名を返す。
  def param(name)
    @params[name.to_s]&.first
  end

  # パラメータのすべての値
  def params(name)
    @params[name.to_s] || []
  end

  def param_names
    @params.keys
  end

  def set_param(name, value)
    @params[name.to_s] = [value]
  end

  # フォームのボタンが押されたかどうか。ほかのサイトのリンクから実行されないよう、
  # 状態を変更する操作はPOSTの場合だけ受け付ける。
  def submitted?(name)
    ENV['REQUEST_METHOD'] == 'POST' && !param(name).to_s.empty?
  end

  # アップロードされたファイル（IO。read、content_type等が使える）
  def upload(name)
    @uploads[name.to_s]
  end

  def cookie(name)
    @cgi.cookies[name.to_s].first
  end

  # Cookieを出力する（HTTPヘッダなので、本文やリダイレクトより前に呼び出すこと）。
  # secondsは有効期限までの秒数で、負の値なら削除になる。
  def print_cookie(wiki, name, value, seconds)
    expires = (Time.now + seconds).getgm.strftime('%a, %d %b %Y %H:%M:%S GMT')
    $stdout.print "Set-Cookie: #{name}=#{::CGI.escape(value.to_s)}; path=#{Util.cookie_path(wiki)}; " \
                  "expires=#{expires}; HttpOnly; SameSite=Lax#{'; Secure' if scheme == 'https'}\n"
  end

  #=============================================================================
  # URL
  #=============================================================================

  def path_info
    ENV['PATH_INFO'].to_s.delete_prefix(ENV['SCRIPT_NAME'].to_s)
  end

  # スクリプトのURL。absolute: trueならホスト名を含めない。
  def url(path_info: false, absolute: false)
    url = ENV['SCRIPT_NAME'].to_s
    url += self.path_info if path_info
    absolute ? url : "#{scheme}://#{host}#{url}"
  end

  # 現在のページに遷移するためのURL
  def get_url
    query = param_names.map { |name| "#{Util.url_encode(name)}=#{Util.url_encode(param(name))}" }
    query.empty? ? url : "#{url}?#{query.join('&')}"
  end

  #=============================================================================
  # セッション
  #=============================================================================

  # タイムアウトしているセッションを破棄する
  def remove_session(wiki)
    limit = Time.now - 60 * wiki.config('session_limit').to_i
    Dir.glob(File.join(wiki.config('session_dir'), 'cgisess_*')) do |file|
      File.unlink(file) if File.mtime(file) < limit
    rescue Errno::ENOENT
      next # ほかのプロセスが先に削除した
    end
  end

  # セッションを取得する。存在しない場合、startがtrueなら新しく作成し、
  # そうでなければnilを返す。
  def get_session(wiki, start = false)
    return @session if @session

    dir      = wiki.config('session_dir')
    @session = Session.load(dir, cookie(SESSION_COOKIE))
    @session ||= Session.new(dir) if start
    print_session_cookie(wiki, @session.id, 60 * wiki.config('session_limit').to_i) if @session
    @session
  end

  # セッションとCookieを破棄する
  def delete_session(wiki)
    get_session(wiki)&.delete
    @session = nil
    print_session_cookie(wiki, '', -86_400)
  end

  # 終了時に呼び出される
  def finalize
    @session = nil
  end

  private

  def store_params(name, values)
    @params[name] = values.map do |value|
      if value.respond_to?(:original_filename) && !value.original_filename.to_s.empty?
        @uploads[name] ||= value
        decode(value.original_filename)
      else
        decode(value)
      end
    end
  end

  # ページはEUC-JPで出力しているので、パラメータもEUC-JPで送られてくる。
  # 携帯電話ではフォームがShift_JIS、リンクがEUC-JPになる。
  def decode(bytes)
    bytes = bytes.to_s
    if Util.handyphone? && !bytes.dup.force_encoding(Encoding::CP51932).valid_encoding?
      return bytes.dup.force_encoding(Encoding::Windows_31J)
                  .encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
    end
    Util.from_euc(bytes)
  end

  def scheme
    %w[on 1].include?(ENV['HTTPS'].to_s.downcase) ? 'https' : 'http'
  end

  def host
    host = ENV['HTTP_HOST'].to_s
    return host if host.match?(/\A[\w.\-:\[\]]+\z/)

    port = ENV['SERVER_PORT'].to_s
    host = ENV['SERVER_NAME'].to_s
    ['', '80', '443'].include?(port) ? host : "#{host}:#{port}"
  end

  def print_session_cookie(wiki, value, seconds)
    print_cookie(wiki, SESSION_COOKIE, value, seconds)
  end

  #=============================================================================
  # ファイルに保存するセッション
  #=============================================================================
  class Session
    ID_PATTERN = /\A[0-9a-f]{32}\z/

    attr_reader :id

    # 保存済みのセッションを読み込む（存在しなければnil）
    def self.load(dir, id)
      # IDはファイル名に使うので、形式を必ず確認する
      return unless id.to_s.match?(ID_PATTERN)

      file = File.join(dir, "cgisess_#{id}")
      data = JSON.parse(File.read(file, encoding: 'UTF-8'))
      File.utime(nil, nil, file) # 有効期限を延長
      new(dir, id, data)
    rescue Errno::ENOENT, JSON::ParserError
      nil
    end

    def initialize(dir, id = SecureRandom.hex(16), data = {})
      @id   = id
      @file = File.join(dir, "cgisess_#{id}")
      @data = data
    end

    def param(name)
      @data[name]
    end

    def set_param(name, value)
      @data[name] = value
    end

    # ファイルに保存する
    def flush
      tmp = "#{@file}.#{Process.pid}.tmp"
      File.write(tmp, JSON.generate(@data), perm: 0o600)
      File.rename(tmp, @file)
    end

    def delete
      File.unlink(@file)
    rescue Errno::ENOENT
      nil
    end
  end
end
