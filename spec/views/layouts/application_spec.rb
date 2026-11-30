# frozen_string_literal: true

require "rails_helper"

RSpec.describe "layouts/application", type: :view do
  before do
    without_partial_double_verification do
      allow(view).to receive(:signed_in?).and_return(false)
    end
    assign(:events, [])
    assign(:page, 1)
  end

  it "shows flash messages" do
    flash[:alert] = "Please sign in to vote."

    render template: "events/index", layout: "layouts/application"

    expect(rendered).to include("Please sign in to vote.")
    expect(rendered).to include('role="status"')
  end

  it "escapes flash messages" do
    flash[:alert] = "<b>bold</b>"

    render template: "events/index", layout: "layouts/application"

    expect(rendered).to include("&lt;b&gt;bold&lt;/b&gt;")
  end
end
