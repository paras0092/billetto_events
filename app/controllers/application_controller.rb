# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include Clerk::Authenticatable

  allow_browser versions: :modern

  helper_method :current_user_id, :signed_in?

  private

  def current_user_id
    clerk.user_id
  end

  def signed_in?
    current_user_id.present?
  end

  def require_authentication!
    return if signed_in?

    respond_to do |format|
      format.any(:html, :turbo_stream) { redirect_to root_path, alert: "Please sign in to vote.", status: :see_other }
      format.any { head :unauthorized }
    end
  end
end
