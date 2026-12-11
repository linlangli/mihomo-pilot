# frozen_string_literal: true

require 'securerandom'

module PilotSavedProfiles
  DEFAULT_PROFILE = 'default'
  PROFILE_FILES = %w[subscriptions.json base.yaml policies.json groups.json proxy-domains.json domain-overrides.json].freeze

  def saved_profiles
    profiles = {DEFAULT_PROFILE => '默认配置'}
    Dir.glob(File.join(STATE, 'profiles', '*', 'name.json')).sort.each do |path|
      id = File.basename(File.dirname(path))
      profiles[id] = JSON.parse(File.read(path)) if id.match?(/\A[0-9a-f]{32}\z/)
    end
    profiles
  end

  def profile_id
    @profile_id || DEFAULT_PROFILE
  end

  def profile_state
    profile_id == DEFAULT_PROFILE ? STATE : File.join(STATE, 'profiles', profile_id)
  end

  def with_profile(id)
    previous = @profile_id
    raise '此配置不存在，请重新选择。' unless saved_profiles.key?(id)
    @profile_id = id
    yield
  ensure
    @profile_id = previous
  end

  def choose_profile(title)
    profiles = saved_profiles
    return DEFAULT_PROFILE if profiles.size == 1
    ids = profiles.keys
    i = menu(title, profiles.values, ids.index(profile_id) || 0)
    ids[i] if i
  end

  def manage_saved_profiles
    case menu("管理配置\n当前编辑：#{saved_profiles.fetch(profile_id)}", ['新建空白配置', '复制当前配置', '切换编辑配置', '重命名当前配置'])
    when 0 then save_named_profile(copy: false)
    when 1 then save_named_profile(copy: true)
    when 2
      id = choose_profile('选择接下来要编辑的配置')
      @profile_id = id if id
    when 3 then rename_saved_profile
    end
  end

  def save_named_profile(copy:)
    name = ask('输入新配置名称')
    source = profile_state
    FileUtils.mkdir_p(source, mode: 0700)
    with_profile_catalog_lock do
      validate_profile_name(name)
      File.open(File.join(source, 'sync.lock'), File::RDWR | File::CREAT, 0600) do |lock|
        raise '当前配置正在使用，请稍后重试。' unless lock.flock(File::LOCK_EX | File::LOCK_NB)
        id = SecureRandom.hex(16)
        destination = File.join(STATE, 'profiles', id)
        if copy
          PROFILE_FILES.each do |filename|
            path = File.join(source, filename)
            write_private(File.join(destination, filename), File.binread(path)) if File.file?(path)
          end
        end
        registry = File.join(destination, 'subscriptions.json')
        write_private(registry, '[]') unless File.file?(registry)
        write_private(File.join(destination, 'name.json'), JSON.generate(name))
        @profile_id = id
      end
    end
  end

  def rename_saved_profile
    raise '请先切换到需要重命名的自定义配置。' if profile_id == DEFAULT_PROFILE
    name = ask('输入新的配置名称')
    with_profile_catalog_lock do
      validate_profile_name(name, except: profile_id)
      write_private(File.join(profile_state, 'name.json'), JSON.generate(name))
    end
  end

  def validate_profile_name(name, except: nil)
    raise '配置名称须在 1 到 60 个字符内，且不能包含控制字符。' unless name.length.between?(1, 60) && !name.match?(/[[:cntrl:]]/)
    raise '配置名称已存在。' if saved_profiles.any? { |id, label| id != except && label == name }
  end

  def with_profile_catalog_lock
    FileUtils.mkdir_p(STATE, mode: 0700)
    File.open(File.join(STATE, 'profiles.lock'), File::RDWR | File::CREAT, 0600) do |lock|
      lock.flock(File::LOCK_EX)
      yield
    end
  end

  def registry_path
    File.join(profile_state, 'subscriptions.json')
  end

  def proxy_domains_path
    File.join(profile_state, 'proxy-domains.json')
  end
end
