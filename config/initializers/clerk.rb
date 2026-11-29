# frozen_string_literal: true

# clerk-sdk-ruby adds its Rack middleware automatically. The middleware verifies
# the Clerk session token on every request, so it needs the secret key at boot.
Clerk.configure do |config|
  config.secret_key = ENV.fetch("CLERK_SECRET_KEY") do
    raise KeyError, "CLERK_SECRET_KEY is not set (see .env.example)" unless Rails.env.test?

    "sk_test_placeholder"
  end
end
