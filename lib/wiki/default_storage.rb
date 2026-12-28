# frozen_string_literal: true

require 'fileutils'
require_relative '../util'

class Wiki
  ##############################################################################
  #
  # デフォルトのストレージ（Wiki::DefaultStorageからの移植）
  #
  # ページを1ページ1ファイルで保存する。setup.datのbackupが1または省略の場合は
  # 1世代のみ、2以上の場合はその世代数、0の場合は無制限にバックアップする。
  #
  ##############################################################################
  class DefaultStorage
    MODTIME_FILE   = 'modtime.dat'    # ページの最終更新日時
    PAGE_LIST_FILE = 'pagelist.cache' # ページの一覧
    SHOWLEVEL_FILE = 'showlevel.log'  # ページの参照レベル

    def initialize(wiki)
      @wiki   = wiki
      backup  = wiki.config('backup').to_s
      @backup = backup.empty? ? 1 : backup.to_i

      @exists_cache = {}
      @freeze_lists = {}
      @show_levels  = {}
    end

    #===========================================================================
    # ページ
    #===========================================================================

    # ページのソース（存在しなければ空文字列）。pathは子Wikiのパス。
    def get_page(page, path = nil)
      read_file(page_file(page, path))
    end

    def page_exists(page, path = nil)
      @exists_cache.fetch([path.to_s, page]) do |key|
        @exists_cache[key] = File.exist?(page_file(page, path))
      end
    end

    # ページを保存する。内容が空の場合は削除する。sageが真なら更新日時を変えない。
    # 内容に変更がなかった場合はfalseを返す。
    def save_page(page, content, sage = nil)
      page    = Util.trim(page)
      content = content.to_s.gsub(/\r\n?/, "\n")
      content = '' if content.match?(/\A\n+\z/)
      file    = page_file(page)

      Util.with_lock(file, 1) do
        old = get_page(page)
        return false if !old.empty? && old == content

        if old.empty?
          # 制限されていたページを作り直す（復元する）場合は、その設定を引き継ぐ
          @wiki.set_page_level(page, default_page_level) unless get_page_level(page).positive?
        else
          write_backup(page, old)
        end
        create_modtime_file

        if content.empty?
          remove_page(page, file)
        else
          update_page_list(page, :create) if old.empty?
          write_file("#{file}.tmp", content)
          update_modtime { |modtime| modtime[page] = Time.now.to_i } unless sage.to_i == 1
          File.rename("#{file}.tmp", file)
        end
      end
      @exists_cache.delete(['', page])
      true
    end

    # ページ名の一覧。sortは'name'（名前順）または'last_modified'（新着順）、
    # permitは'all'、'show'（参照可能）、'modify'（編集可能）のいずれか。
    # maxを指定すると先頭からその件数だけ返す。
    def get_page_list(sort: 'name', permit: 'all', max: 0)
      list = load_page_list
      case permit
      when 'all'    then nil
      when 'show'   then list = list.select { |page| @wiki.can_show(page) }
      when 'modify' then list = list.select { |page| @wiki.can_modify_page(page) }
      else raise ArgumentError, 'permitオプションの指定が不正です。'
      end

      case sort
      when 'name' then list = list.sort_by { |page| Util.to_euc(page) }
      when 'last_modified'
        list = list.each_with_index
                   .sort_by { |page, index| [-get_last_modified2(page).to_i, index] }.map(&:first)
      else raise ArgumentError, 'sortオプションの指定が不正です。'
      end
      max.to_i.zero? ? list : list.first(max.to_i)
    end

    # ファイルの更新日時（エポック秒。ページがなければnil）
    def get_last_modified(page)
      File.mtime(page_file(page)).to_i
    rescue Errno::ENOENT
      nil
    end

    # 記録されている更新日時（「タイムスタンプを更新しない」で保存した場合は変わらない）
    def get_last_modified2(page)
      @modtime ||= Util.load_config_hash(@wiki, MODTIME_FILE)
      time = @modtime[page]
      time ? time.to_i : get_last_modified(page)
    end

    #===========================================================================
    # バックアップ
    #===========================================================================

    # 1世代のみなら'single'、世代バックアップなら'all'
    def backup_type
      @backup == 1 ? 'single' : 'all'
    end

    # バックアップ時刻の一覧（新しい順）。1世代のみの設定ではnil。
    def get_backup_list(page)
      return if @backup == 1

      backup_files(page).reverse.map { |file| File.mtime(file).to_i }
    end

    # バックアップの内容。世代は古いものから順に0～で、省略すると最新。
    def get_backup(page, generation = nil)
      return read_file(backup_file(page)) if @backup == 1

      generation = backup_files(page).size - 1 if generation.to_s.empty?
      read_file(backup_file(page, generation.to_i + 1))
    end

    # 世代バックアップをすべて削除する
    def delete_backup_files(page)
      File.unlink(*backup_files(page))
    end

    #===========================================================================
    # 凍結
    #===========================================================================

    def freeze_page(page)
      return if is_freeze(page)

      Util.with_lock(freeze_file) do
        File.binwrite(freeze_file, Util.to_euc("#{page}\n"), mode: 'a')
      end
      @freeze_lists.delete('')
    end

    def un_freeze_page(page)
      return unless is_freeze(page)

      Util.with_lock(freeze_file) do
        list = read_file(freeze_file).split("\n") - [page]
        write_file(freeze_file, list.map { |name| "#{name}\n" }.join)
      end
      @freeze_lists.delete('')
    end

    def get_freeze_list(path = nil)
      @freeze_lists[path.to_s] ||= read_file(freeze_file(path)).split("\n")
    end

    def is_freeze(page, path = nil)
      get_freeze_list(path).include?(page)
    end

    #===========================================================================
    # 参照レベル
    #===========================================================================

    # 参照レベルを設定する。levelがnilの場合は設定を削除する。
    def set_page_level(page, level)
      Util.sync_update_config(@wiki, SHOWLEVEL_FILE) do |levels|
        level.nil? ? levels.delete(page) : levels[page] = level.to_s
        levels
      end
      @show_levels.delete('')
    end

    # 参照レベルを取得する。pageがnilの場合は全ページ分をHashで返す。
    def get_page_level(page, path = nil)
      path   = path.to_s
      levels = @show_levels[path] ||= Util.load_config_hash(
        @wiki, path.empty? ? SHOWLEVEL_FILE : "#{path}/#{SHOWLEVEL_FILE}"
      ).transform_values(&:to_i)
      page.nil? ? levels : levels.fetch(page, 0)
    end

    # 終了時に呼び出される
    def finalize; end

    private

    #===========================================================================
    # ファイル操作
    #===========================================================================

    def read_file(file)
      Util.from_euc(File.binread(file))
    rescue Errno::ENOENT
      +''
    end

    def write_file(file, text)
      File.binwrite(file, Util.to_euc(text))
    end

    def page_file(page, path = nil)
      dir = @wiki.config('data_dir')
      dir = "#{dir}/#{path}" unless path.to_s.empty?
      Util.make_filename(dir, Util.url_encode(page), 'wiki')
    end

    def freeze_file(path = nil)
      dir = @wiki.config('log_dir')
      dir = "#{dir}/#{path}" unless path.to_s.empty?
      "#{dir}/#{@wiki.config('freeze_file')}"
    end

    #===========================================================================
    # 保存処理の部品
    #===========================================================================

    # 新しいページの参照レベル（作成者に応じたもの。ただしrefer_levelが上限）
    def default_page_level
      login = @wiki.get_login_info
      level = if login.nil? then 0
              elsif login['type'].to_i.zero? then 2
              else 1
              end
      [level, @wiki.config('refer_level').to_i].min
    end

    def remove_page(page, file)
      update_page_list(page, :remove)
      FileUtils.rm_f(file)
      update_modtime { |modtime| modtime.delete(page) }
      # バックアップファイルは残す。その内容を権限のないユーザが読めないように、
      # 参照が制限されている場合は設定も残す（原版では削除される）
      @wiki.set_page_level(page, nil) unless get_page_level(page).positive?
    end

    # 更新日時の記録ファイルがなければ、ファイルの更新日時から作成する
    def create_modtime_file
      return if File.exist?("#{@wiki.config('config_dir')}/#{MODTIME_FILE}")

      times = get_page_list.to_h { |name| [name, get_last_modified(name)] }
      Util.save_config_hash(@wiki, MODTIME_FILE, times)
    end

    def update_modtime
      Util.sync_update_config(@wiki, MODTIME_FILE) do |modtime|
        yield modtime
        modtime
      end
      @modtime = nil
    end

    #===========================================================================
    # ページ一覧のファイル
    #===========================================================================

    def page_list_file
      "#{@wiki.config('log_dir')}/#{PAGE_LIST_FILE}"
    end

    def load_page_list
      create_page_list
      Util.load_config_text(nil, page_list_file).split("\n")
    end

    def create_page_list
      return if File.exist?(page_list_file)

      names = Dir.children(@wiki.config('data_dir')).select { |name| name.end_with?('.wiki') }
      text  = names.map { |name| "#{Util.url_decode(name.delete_suffix('.wiki'))}\n" }.join
      Util.save_config_text(nil, page_list_file, text)
    end

    def update_page_list(page, action)
      create_page_list
      Util.with_lock(page_list_file) do
        list = read_file(page_list_file).split("\n") - [page]
        list << page if action == :create
        write_file("#{page_list_file}.tmp", list.map { |name| "#{name}\n" }.join)
        File.rename("#{page_list_file}.tmp", page_list_file)
      end
    end

    #===========================================================================
    # バックアップのファイル
    #===========================================================================

    def backup_file(page, number = nil)
      Util.make_filename(@wiki.config('backup_dir'), Util.url_encode(page),
                         number ? "#{number}.bak" : 'bak')
    end

    # 世代バックアップのファイル（古い順）
    def backup_files(page)
      number = ->(file) { file[/\.(\d+)\.bak\z/, 1].to_i }
      Dir.glob("#{Util.url_encode(page)}.*.bak", base: @wiki.config('backup_dir'))
         .select { |file| number.(file).positive? }.sort_by(&number)
         .map { |file| "#{@wiki.config('backup_dir')}/#{file}" }
    end

    def write_backup(page, content)
      return write_file(backup_file(page), content) if @backup == 1

      rotate_backups(page)
      last = backup_files(page).last
      write_file(backup_file(page, last ? last[/(\d+)\.bak\z/, 1].to_i + 1 : 1), content)
    end

    # 今回の分を含めて保存世代数に収まるように古いものを削除し、番号を1から振り直す
    def rotate_backups(page)
      return if @backup.zero?

      files = backup_files(page)
      keep  = files.last(@backup - 1)
      File.unlink(*(files - keep))
      keep.each.with_index(1) { |file, number| File.rename(file, backup_file(page, number)) }
    end
  end
end
