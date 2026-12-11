# frozen_string_literal: true

module PilotRunState
  def history
    path = File.join(profile_state, 'menu-history.json')
    File.file?(path) ? JSON.parse(File.read(path)) : {}
  rescue JSON::ParserError
    warn '运行摘要损坏，下次操作后将重新生成。'
    {}
  end

  def record(result)
    FileUtils.mkdir_p(profile_state, mode: 0700)
    File.open(File.join(profile_state, 'history.lock'), File::RDWR | File::CREAT, 0600) do |lock|
      lock.flock(File::LOCK_EX)
      data = history
      details = result.delete('details')
      data['detection'] = {'time' => result['time'], 'details' => details} if details
      data['last'] = result
      data['sync'] = result['time'] if result['loaded']
      write_private(File.join(profile_state, 'menu-history.json'), JSON.generate(data))
    end
  rescue IOError, SystemCallError, JSON::ParserError
    warn '本次运行摘要未能保存。'
  end

  def safe_run_error(error)
    error.instance_of?(RuntimeError) ? error.message : error.class.name
  end

  def print_source_status(last)
    puts "原因：#{last['reason']}" if last['reason']
    labels = {'online' => '在线', 'cache' => '旧缓存已用于检测', 'missing' => '无可用缓存'}
    Array(last['sources']).each { |s| puts "#{s['name']}：#{labels[s['state']]} · #{s['candidates']} 个候选" }
  end

  def show_status(json)
    data = history
    compact = data.select { |k, _| %w[last sync].include?(k) }
    return puts JSON.pretty_generate(compact) if json
    puts "最近成功同步：#{data['sync'] || '暂无'}"
    last = data['last']
    return puts '暂无运行记录' unless last
    puts "#{last['time']}  #{last['action']} · #{last['status']}"
    puts "普通可用 #{last['passed']} / #{last['candidates']}" if last.key?('passed')
    print_source_status(last)
  end

  def base_path
    path = File.join(profile_state, 'base.yaml')
    File.file?(path) ? path : DEFAULT_BASE
  end

  def controller_secret
    value = ENV['OFFERPILOT_API_SECRET']
    return value unless value.to_s.empty?
    path = File.join(STATE, 'controller.key')
    File.read(path).strip if File.file?(path)
  end

  def preview_inputs
    base = File.join(profile_state, 'base.yaml')
    paths = [registry_path, proxy_domains_path, base_path, base, group_path, File.join(profile_state, 'groups.json'),
             File.join(profile_state, 'domain-overrides.json'), TARGET]
    [paths.uniq.map { |p| [p, File.file?(p) ? Digest::SHA256.file(p).hexdigest : nil] },
     CORE, File.stat(CORE).mtime.to_f, active_port]
  end

  def domain_overrides
    path = File.join(profile_state, 'domain-overrides.json')
    return JSON.parse(File.read(path)) if File.file?(path)
    %w[51talk.com 51talk.biz 51talk].map do |value|
      {'kind' => value.include?('.') ? 'DOMAIN-SUFFIX' : 'DOMAIN-KEYWORD', 'target' => 'DIRECT', 'value' => value}
    end
  end
end
