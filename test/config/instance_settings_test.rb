# frozen_string_literal: true

require 'test_helper'

class InstanceSettingsTest < ActiveSupport::TestCase
  USOS = {
    consumer_key:    'key',
    consumer_secret: 'secret',
    base_url:        'https://usos.example',
    university_name: 'Example University',
  }.freeze

  test 'reads the USOS section' do
    stub_credentials(usos: USOS)

    assert InstanceSettings.usos_configured?
    assert_equal 'key', InstanceSettings.usos_consumer_key
    assert_equal 'secret', InstanceSettings.usos_consumer_secret
    assert_equal 'https://usos.example', InstanceSettings.usos_base_url
    assert_equal 'Example University', InstanceSettings.usos_university_name
  end

  test 'USOS login path matches the OmniAuth provider name' do
    assert_equal '/auth/usos', InstanceSettings.usos_login_path
  end

  test 'USOS is optional' do
    stub_credentials({})

    assert_not InstanceSettings.usos_configured?
    assert_nil InstanceSettings.usos_university_name
  end

  test 'a configured USOS section requires every key' do
    stub_credentials(usos: USOS.except(:university_name))

    assert_raises(KeyError) { InstanceSettings.usos_university_name }
  end

  test 'reads the app host' do
    stub_credentials(app: { host: 'app.example' })

    assert_equal 'app.example', InstanceSettings.app_host
  end

  test 'the app host is optional' do
    stub_credentials({})

    assert_nil InstanceSettings.app_host
  end

  test 'the app URL uses http unless the app forces SSL' do
    stub_credentials(app: { host: 'app.example' })
    Rails.configuration.stubs(:force_ssl).returns(false)

    assert_equal 'http://app.example', InstanceSettings.app_url
  end

  test 'the app URL uses https when the app forces SSL' do
    stub_credentials(app: { host: 'app.example' })
    Rails.configuration.stubs(:force_ssl).returns(true)

    assert_equal 'https://app.example', InstanceSettings.app_url
  end

  test 'there is no app URL without a host' do
    stub_credentials({})

    assert_nil InstanceSettings.app_url
  end

  test 'parses trusted proxies given as IPs and CIDRs' do
    stub_credentials(app: { trusted_proxies: ['203.0.113.7', '198.51.100.0/24'] })

    assert_equal [IPAddr.new('203.0.113.7'), IPAddr.new('198.51.100.0/24')], InstanceSettings.trusted_proxies
  end

  test 'no trusted proxies without configuration' do
    stub_credentials({})

    assert_empty InstanceSettings.trusted_proxies
  end

  private

  # Credentials objects answer nested keys with OrderedOptions, which is what InstanceSettings relies on.
  def stub_credentials(values)
    Rails.application.stubs(:credentials).returns(options(values))
  end

  def options(hash)
    nested = hash.transform_values { |value| value.is_a?(Hash) ? options(value) : value }
    ActiveSupport::OrderedOptions.new.update(nested)
  end
end
