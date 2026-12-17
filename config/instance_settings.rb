# frozen_string_literal: true

# The one place that reads instance-specific settings (which university, which host, which proxies)
# from Rails credentials. No other code spells out a credentials key, so a typo fails here, once.
#
# It lives in config/ rather than app/ because initializers and environment files need it, and
# app/ constants cannot be autoloaded that early (see config/application.rb).
#
# Values are read lazily, never cached: assets:precompile runs without the master key, so a missing
# value must not raise at boot, only when something actually needs it.
#
# Expected credentials:
#   usos:
#     consumer_key, consumer_secret, base_url, university_name
#   smtp:
#     user_name, password   (the outgoing mail account; for Gmail an app password, not the login one)
#   app:
#     host           (the public host, e.g. "app.example.com"; used in mailer links and as the
#                      OAuth callback host, so set it in production)
#     trusted_proxies (optional list of IPs or CIDRs, leave out when there is no reverse proxy)
module InstanceSettings
  # OmniAuth strategy name. It is also the path segment: /auth/usos and /auth/usos/callback.
  USOS_PROVIDER = :usos

  class << self
    # USOS login is optional: without a `usos` section the app boots and only that login is unavailable.
    def usos_configured? = credentials.usos.present?

    def usos_login_path = "/auth/#{USOS_PROVIDER}"

    def usos_consumer_key = usos.consumer_key!

    def usos_consumer_secret = usos.consumer_secret!

    def usos_base_url = usos.base_url!

    # nil when USOS is not configured at all, but a configured section without a name is an error.
    def usos_university_name = (usos.university_name! if usos_configured?)

    def app_host = credentials.dig(:app, :host)

    # Outgoing SMTP account. Read without raising: production.rb evaluates these at boot, and
    # assets:precompile has no master key. A missing value surfaces as a delivery error instead.
    def smtp_user_name = credentials.dig(:smtp, :user_name)

    def smtp_password = credentials.dig(:smtp, :password)

    # The sender address of every mail. Gmail rewrites any other From to the account's own address,
    # so the SMTP account is the sender. The placeholder is used where no SMTP account exists (dev, test).
    def mail_from = smtp_user_name.presence || 'from@example.com'

    # Public root URL of the app, nil without app.host. It is https whenever the app forces SSL.
    def app_url
      return if app_host.blank?

      scheme = Rails.configuration.force_ssl ? 'https' : 'http'
      "#{scheme}://#{app_host}"
    end

    # Empty when no proxies are configured, so only Rails' own defaults (private ranges) are trusted.
    def trusted_proxies
      Array(credentials.dig(:app, :trusted_proxies)).map { |proxy| IPAddr.new(proxy) }
    end

    private

    def usos = credentials.usos!

    def credentials = Rails.application.credentials
  end
end
