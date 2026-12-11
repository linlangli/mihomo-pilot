# Run without ClashX, a terminal, or network access.
require 'minitest/autorun'
require 'json'
require 'digest'
require 'uri'
require 'tmpdir'
require 'fileutils'
require_relative '../lib/profile'
require_relative '../lib/saved_profiles'
require_relative '../lib/run_state'
require_relative '../lib/schedule'

class PolicyTest < Minitest::Test
  include PilotProfile
  include PilotSavedProfiles
  include PilotRunState

  def setup
    @dir = Dir.mktmpdir('pilot-policy-test-')
    constants = {STATE: @dir, CORE: RbConfig.ruby, ROOT: @dir, TARGET: File.join(@dir, 'target.yaml'),
                 REGISTRY: File.join(@dir, 'subscriptions.json'), PROXY_DOMAINS: File.join(@dir, 'domains.json'),
                 DEFAULT_BASE: File.join(@dir, 'base.yaml'), TIMEOUT: 5000, TEST_URL: 'http://example.test/204',
                 AI_TEST_URL: 'http://example.test/ai'}
    @constants = constants.keys
    constants.each { |key, value| Object.const_set(key, value) }
  end

  def teardown
    @constants.each { |key| Object.send(:remove_const, key) }
    FileUtils.remove_entry(@dir)
  end

  def proxy_domains
    ['example.org']
  end

  def active_port
    9090
  end

  def test_migration_and_explicit_empty_list
    custom = {'name' => '原分组', 'type' => 'select', 'source' => 'all', 'domains' => []}
    File.write(File.join(STATE, 'groups.json'), JSON.generate([custom]))
    assert_equal default_groups + [custom], custom_groups
    File.write(group_path, '[]')
    assert_empty custom_groups
    assert_equal 'MATCH,REJECT', configured_rules.last
  end

  def test_dynamic_members_and_default_routes
    specs = default_groups
    ai = specs.find { |g| g['name'] == 'Ai' }
    ai.merge!('name' => '应用', 'type' => 'url-test', 'source' => 'all',
              'check' => {'url' => 'https://example.test/ping', 'interval' => 60, 'timeout' => 800, 'expected-status' => 201})
    compiled = compile_groups(specs, ['唯一可用'], [])
    group = compiled.find { |g| g['name'] == '应用' }
    assert_equal [['唯一可用'], 'url-test', 201, 60], group.values_at('proxies', 'type', 'expected-status', 'interval')
    assert_includes configured_rules(specs), 'RULE-SET,ai,应用'
    ai['source'] = 'selected'
    ai['members'] = ['坏节点']
    assert_equal ['REJECT'], compile_groups(specs, ['唯一可用'], []).find { |g| g['name'] == '应用' }.fetch('proxies')
    ai['include'] = ['应用']
    assert_raises(RuntimeError) { validate_groups(specs) }
  end

  def test_rule_precedence_and_sensitive_diff
    File.write(File.join(STATE, 'domain-overrides.json'), JSON.generate([
      {'kind' => 'DOMAIN-SUFFIX', 'value' => 'example.org', 'target' => 'DIRECT'},
      {'kind' => 'DOMAIN-SUFFIX', 'value' => 'ads.example.org', 'target' => 'REJECT'}]))
    rules = configured_rules
    assert_equal %w[DOMAIN-SUFFIX,ads.example.org,REJECT DOMAIN-SUFFIX,example.org,DIRECT], rules.first(2)
    cfg = {'proxies' => [], 'proxy-groups' => [], 'rules' => rules}
    diff, = capture_io { print_diff(profile_summary(cfg), profile_summary(cfg.merge('dns' => {'secret' => 'PRIVATE'}, 'mixed-port' => 1234, 'rule-providers' => {}))) }
    %w[dns mixed-port rule-providers].each { |key| assert_includes diff, key }
    refute_includes diff, 'PRIVATE'
  end

  def test_preview_dependency_changes
    previous = preview_inputs
    File.write(group_path, '[]')
    refute_equal previous, preview_inputs
    previous = preview_inputs
    File.write(TARGET, 'changed')
    refute_equal previous, preview_inputs
  end

  def test_schedule_command_is_explicit_and_plist_is_valid
    xml = PilotSchedule.plist(17)
    assert_includes xml, '<integer>1020</integer>'
    assert_includes xml, '<string>sync</string>'
    refute_includes xml, 'API_SECRET'
    path = File.join(@dir, 'job.plist')
    File.write(path, xml)
    assert system('/usr/bin/plutil', '-lint', path, out: File::NULL) if RUBY_PLATFORM.include?('darwin')
  end
end
