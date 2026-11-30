# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationController, type: :controller do
  controller do
    before_action :require_authentication!

    def index = render(plain: "secret page for #{current_user_id}")
  end

  let(:clerk) { instance_double(Clerk::Proxy, user_id: nil, user: nil) }

  before { allow(controller).to receive(:clerk).and_return(clerk) }

  def signed_in_as(user_id)
    allow(clerk).to receive(:user_id).and_return(user_id)
  end

  it "blocks a guest (HTML)" do
    get :index

    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq("Please sign in to vote.")
  end

  it "blocks a guest (Turbo)" do
    request.headers["Accept"] = "text/vnd.turbo-stream.html, text/html"

    get :index

    expect(response).to have_http_status(:see_other)
    expect(response).to redirect_to(root_path)
  end

  it "blocks a guest (JSON)" do
    get :index, format: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it "lets a signed-in user through" do
    signed_in_as("user_123")

    get :index

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("user_123")
  end

  it "treats a blank user id as a guest" do
    signed_in_as("")

    get :index

    expect(response).to redirect_to(root_path)
  end

  it "reports whether someone is signed in" do
    expect(controller.send(:signed_in?)).to be(false)

    signed_in_as("user_123")

    expect(controller.send(:signed_in?)).to be(true)
  end

  it "reads the ID from the verified session, not the API" do
    signed_in_as("user_123")

    get :index

    expect(clerk).to have_received(:user_id).at_least(:once)
    expect(clerk).not_to have_received(:user)
  end
end
