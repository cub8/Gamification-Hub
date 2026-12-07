# frozen_string_literal: true

# User guides. Reading them needs no account, so the login screen can link
# here; only hiding the dashboard banner is tied to a user.
class InstructionsController < ApplicationController
  skip_before_action :authenticate!, except: :dismiss
  before_action :use_guest_layout, unless: -> { current_user }

  def index
    redirect_to instruction_path(InstructionGuide.default_for(current_user))
  end

  def show
    @guide = InstructionGuide.find(params[:guide])
    raise ActiveRecord::RecordNotFound unless @guide

    @tabs = InstructionGuide.tabs_for(current_user)
  end

  def dismiss
    current_user.update!(instructions_hidden: true)

    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.remove('instructions-banner') }
      format.html { redirect_to home_path, status: :see_other }
    end
  end

  private

  def use_guest_layout
    @chrome = false
    @wide_auth_card = true
  end
end
