# frozen_string_literal: true

module ClerkHelper
  CLERK_JS_VERSION = "6"
  CLERK_UI_VERSION = "1"

  def clerk_publishable_key
    ENV["CLERK_PUBLISHABLE_KEY"].presence
  end

  def clerk_frontend_api_url
    ENV["CLERK_FRONTEND_API_URL"].presence&.chomp("/")
  end

  def clerk_enabled?
    clerk_publishable_key.present? && clerk_frontend_api_url.present?
  end

  def clerk_script_url
    "#{clerk_frontend_api_url}/npm/@clerk/clerk-js@#{CLERK_JS_VERSION}/dist/clerk.browser.js"
  end

  def clerk_ui_script_url
    "#{clerk_frontend_api_url}/npm/@clerk/ui@#{CLERK_UI_VERSION}/dist/ui.browser.js"
  end
end
