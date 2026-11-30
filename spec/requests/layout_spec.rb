# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Layout", type: :request do
  def stub_env(values)
    allow(ENV).to receive(:[]).and_call_original
    values.each { |name, value| allow(ENV).to receive(:[]).with(name).and_return(value) }
  end

  let(:clerk_keys) do
    { "CLERK_PUBLISHABLE_KEY" => "pk_test_abc", "CLERK_FRONTEND_API_URL" => "https://example.clerk.accounts.dev" }
  end

  it "shows sign-in and sign-up buttons to guests" do
    get root_path

    expect(response.body).to include("clerk-auth#signIn", "clerk-auth#signUp")
  end

  it "shows the user menu to signed-in users" do
    sign_in_as("user_1")

    get root_path

    expect(response.body).to include('data-clerk-auth-target="userButton"')
    expect(response.body).not_to include("clerk-auth#signIn")
  end

  it "tells the browser who the server thinks is signed in" do
    get root_path
    expect(response.body).to include('data-clerk-auth-signed-in-value="false"')

    sign_in_as("user_1")
    get root_path
    expect(response.body).to include('data-clerk-auth-signed-in-value="true"')
  end

  it "loads Clerk's scripts when Clerk is configured" do
    stub_env(clerk_keys)

    get root_path

    expect(response.body).to include(
      "https://example.clerk.accounts.dev/npm/@clerk/clerk-js@#{ClerkHelper::CLERK_JS_VERSION}/dist/clerk.browser.js",
      "https://example.clerk.accounts.dev/npm/@clerk/ui@#{ClerkHelper::CLERK_UI_VERSION}/dist/ui.browser.js",
      'data-clerk-publishable-key="pk_test_abc"'
    )
  end

  it "does not load Clerk's scripts without its keys" do
    stub_env("CLERK_PUBLISHABLE_KEY" => nil, "CLERK_FRONTEND_API_URL" => nil)

    get root_path

    expect(response.body).not_to include("clerk.browser.js")
    expect(response.body).not_to include("ui.browser.js")
  end

  it "does not load Clerk's scripts with only one key" do
    stub_env(clerk_keys.merge("CLERK_FRONTEND_API_URL" => ""))

    get root_path

    expect(response.body).not_to include("clerk.browser.js")
  end

  it "never puts the secret key in the page" do
    stub_env(clerk_keys.merge("CLERK_SECRET_KEY" => "sk_test_never_show_me"))

    get root_path

    expect(response.body).not_to include("sk_test_never_show_me")
  end
end
