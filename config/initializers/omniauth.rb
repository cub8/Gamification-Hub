# frozen_string_literal: true

unless InstanceSettings.usos_configured?
  Rails.logger.warn(
    "=============================\n\n" \
    "No USOS credentials found!\n\n" \
    '=============================',
  )

  return
end

Rails.application.config.middleware.use OmniAuth::Builder do
  provider :oauth, {
    name:            InstanceSettings::USOS_PROVIDER,
    consumer_key:    InstanceSettings.usos_consumer_key,
    consumer_secret: InstanceSettings.usos_consumer_secret,
    client_options:  {
      site:               InstanceSettings.usos_base_url,
      request_token_path: '/services/oauth/request_token',
      authorize_path:     '/services/oauth/authorize',
      access_token_path:  '/services/oauth/access_token',
      redirect_uri:       InstanceSettings.usos_callback_url,
    },
    request_params:  {
      scopes: 'email|studies',
    },
  }
end
