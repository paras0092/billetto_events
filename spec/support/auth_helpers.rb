# frozen_string_literal: true

module AuthHelpers
  def sign_in_as(user_id)
    allow_any_instance_of(ApplicationController).to receive(:current_user_id).and_return(user_id)
  end
end

RSpec.configure do |config|
  config.include AuthHelpers, type: :request
  config.include AuthHelpers, type: :system
end
