# frozen_string_literal: true

class UsosApiClient
  attr_reader :access_token

  def initialize(token, secret)
    consumer = OAuth::Consumer.new(
      InstanceSettings.usos_consumer_key,
      InstanceSettings.usos_consumer_secret,
      site: InstanceSettings.usos_base_url,
    )

    @access_token = OAuth::AccessToken.new(consumer, token, secret)
  end

  def get_user_data(fields)
    base_path = '/services/users/user?fields='
    fields_string = fields.join('|')
    full_path = "#{base_path}#{fields_string}"
    response = @access_token.get(full_path)

    JSON.parse(response.body)
  end
end
