# frozen_string_literal: true

class Auth::UsosController < ApplicationController
  class InvalidProviderError < StandardError; end

  include Auth::SignIn
  include LoggedUserRedirector

  skip_before_action :authenticate!
  before_action :redirect_logged_user

  def create
    provider = find_provider
    builder = SessionUserBuilder.new(provider)
    user = builder.build

    sign_in_and_redirect(user)
  rescue InvalidProviderError
    redirect_to root_path, alert: t('auth.flash.invalid_provider')
  rescue Providers::InvalidAuthError
    redirect_to root_path, alert: t('auth.flash.invalid_auth')
  end

  def failure
    Rails.logger.info("USOS login failed: #{params[:message]} (strategy: #{params[:strategy]})")
    redirect_to login_path, alert: t('auth.flash.usos_failure')
  end

  private

  def find_provider
    case params['provider']
    when InstanceSettings::USOS_PROVIDER.to_s
      auth = request.env['omniauth.auth']
      Providers::UsosAdapter.new(auth)
    else
      raise InvalidProviderError
    end
  end
end
