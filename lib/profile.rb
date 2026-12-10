# frozen_string_literal: true

module PilotProfile
  STRATEGIES = {'fallback' => '故障切换 · 按顺序使用首个可用节点',
                'url-test' => '自动测速 · 优先低延迟节点',
                'select' => '手动选择 · 在 ClashX 中切换节点'}.freeze

  def plain_node(name)
    name.sub(/【纯净度 (?:\d+(?:\.\d+)?\/100|未知)】\z/, '')
  end

  def custom_groups
    path = File.join(STATE, 'groups.json')
    File.exist?(path) ? JSON.parse(File.read(path)) : []
  end

  def validate_groups(groups)
    names = %w[DIRECT REJECT REJECT-DROP PASS COMPATIBLE GLOBAL Proxies 自动切换 Ai Final].map(&:downcase)
    domains = []
    groups.each do |g|
      name = g.fetch('name')
      raise '组名已占用或含有逗号、控制字符，请使用其他名称（例如「我的 AI」）' if name.strip.empty? || name.match?(/[,[:cntrl:]]/) || names.include?(name.downcase)
      names << name.downcase
      raise '不支持的策略' unless STRATEGIES.key?(g['type'])
      raise '请选择成员来源' unless %w[all ai keyword selected].include?(g['source'])
      raise '请输入节点关键字' if g['source'] == 'keyword' && g['keyword'].to_s.empty?
      raise '至少选择一个成员' if g['source'] == 'selected' && Array(g['members']).empty?
      g.fetch('domains').each do |domain|
        raise '域名格式有误' unless normalize_proxy_domain(domain) == domain
        raise "域名 #{domain} 已绑定分组" if domains.include?(domain)
        domains << domain
      end
    end
  end

  def compile_groups(specs, normal, ai)
    validate_groups(specs)
    specs.map do |g|
      members = case g['source']
                when 'all' then normal
                when 'ai' then ai
                when 'keyword' then normal.select { |n| plain_node(n).downcase.include?(g.fetch('keyword').downcase) }
                when 'selected'
                  available = (normal | ai).map { |n| [plain_node(n), n] }.to_h
                  g.fetch('members').map { |n| available[n] }.compact
                end
      raise "「#{g['name']}」没有可用成员，请调整成员范围后重新预演" if members.empty?
      group = {'name' => g['name'], 'type' => g['type'], 'proxies' => members}
      unless g['type'] == 'select'
        url = g['source'] == 'ai' ? AI_TEST_URL : TEST_URL
        group.merge!('url' => url, 'interval' => 300)
      end
      group
    end
  end

  def profile_yaml(data)
    YAML.safe_load(data, permitted_classes: [], permitted_symbols: [], aliases: true)
  end

  def profile_summary(config)
    groups = config.fetch('proxy-groups')
    ai = groups.find { |g| g['name'] == 'Ai' }
    nodes = config.fetch('proxies').to_h do |n|
      key = plain_node(n.fetch('name'))
      [key, Digest::SHA256.hexdigest(JSON.generate(n.reject { |k, _| k == 'name' }.sort.to_h))]
    end
    policies = groups.to_h do |g|
      [g.fetch('name'), [g['type'], Array(g['proxies']).map { |member| plain_node(member) }]]
    end
    {nodes: nodes.keys, node_settings: nodes, groups: policies.keys, policies: policies,
     ai: ai && plain_node(ai.fetch('proxies').first.to_s), rules: config.fetch('rules')}
  end

  def print_diff(old, current)
    puts '首次生成，本工作目录尚无已同步的配置。' unless old
    old ||= {nodes: [], rules: [], groups: [], ai: nil}
    {nodes: '节点', groups: '策略组', rules: '规则'}.each do |key, label|
      added = current[key] - old[key]
      removed = old[key] - current[key]
      puts "#{label}：新增 #{added.size} · 移除 #{removed.size}"
      puts "  ＋ #{added.join('、')}" if added.any? && (key != :rules || old[:rules].any?)
      puts "  － #{removed.join('、')}" if removed.any?
    end
    (old[:groups] & current[:groups]).each do |name|
      previous = old[:policies][name]
      policy = current[:policies][name]
      next if previous == policy
      puts "策略组「#{name}」：#{previous.first} → #{policy.first}，成员或顺序#{previous.last == policy.last ? '保持一致' : '已更新'}"
    end
    changed = (old[:nodes] & current[:nodes]).select { |n| old[:node_settings][n] != current[:node_settings][n] }
    puts "节点连接参数更新：#{changed.join('、')}" unless changed.empty?
    if old[:rules] != current[:rules] && old[:rules].sort == current[:rules].sort
      puts '规则匹配顺序已变化。'
    end
    puts "Ai 首选：#{old[:ai] || '无'} → #{current[:ai]}" if old[:ai] != current[:ai]
  end

  def explain_route(domain, rules)
    uncertain = []
    rules.each do |rule|
      kind, value, target = rule.split(',')
      matches = case kind
                when 'DOMAIN' then domain == value
                when 'DOMAIN-SUFFIX' then domain == value || domain.end_with?(".#{value}")
                when 'DOMAIN-KEYWORD' then domain.include?(value)
                when 'MATCH' then true
                else
                  uncertain << value
                  false
                end
      next unless matches
      puts "#{domain} → #{target || value}（#{rule}）"
      puts "前置规则集或 IP 条件可能先命中，需实际连接确认：#{uncertain.join('、')}" unless uncertain.empty?
      return
    end
    puts '需实际连接确认。'
  end
end
