# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billetto::Adapter do
  subject(:adapter) do
    described_class.new(base_url: "https://billetto.test/api/v3", key_id: "key", secret: "secret",
                        page_size: 10, retry_interval: 0)
  end

  let(:url) { "https://billetto.test/api/v3/public/events" }
  let(:json_headers) { { "Content-Type" => "application/json" } }
  let(:page_one) { Rails.root.join("spec/fixtures/billetto/public_events.json").read }
  let(:page_two) { Rails.root.join("spec/fixtures/billetto/public_events_page_2.json").read }
  let(:first_id) { JSON.parse(page_one)["data"].first["id"] }
  let(:cursor_one) { URI.decode_www_form(URI(JSON.parse(page_one)["next_url"]).query).to_h["after"] }
  let(:cursor_two) { URI.decode_www_form(URI(JSON.parse(page_two)["next_url"]).query).to_h["after"] }
  let(:invalid_credentials) { { error: { message: "Invalid credentials", type: "authentication_error" } }.to_json }

  def stub_any(*responses)
    stub_request(:get, url).with(query: hash_including({})).to_return(*responses)
  end

  def stub_first_page
    stub_request(:get, url)
      .with(query: { "limit" => "10" }, headers: { "Api-Keypair" => "key:secret", "Accept" => "application/json" })
      .to_return(status: 200, body: page_one, headers: json_headers)
  end

  it "sends the key pair and returns the events" do
    stub_first_page

    page = adapter.list_events

    expect(page.events.size).to eq(10)
    expect(page.events.first["id"]).to eq(first_id)
    expect(page.next_cursor).to eq(cursor_one)
  end

  it "keeps the API version in the path" do
    stub_first_page

    expect(adapter.list_events).to be_a(Billetto::Page)
  end

  it "requests the page after the cursor" do
    stub_request(:get, url)
      .with(query: { "limit" => "10", "after" => cursor_one })
      .to_return(status: 200, body: page_two, headers: json_headers)

    expect(adapter.list_events(cursor: cursor_one).next_cursor).to eq(cursor_two)
  end

  it "marks the last page" do
    stub_any(status: 200, body: { data: [], has_more: false }.to_json, headers: json_headers)

    expect(adapter.list_events).to be_last
  end

  it "raises Unauthorized on 401 without retrying" do
    stub = stub_any(status: 401, body: invalid_credentials, headers: json_headers)

    expect { adapter.list_events }.to raise_error(Billetto::Unauthorized, /HTTP 401: Invalid credentials/)
    expect(stub).to have_been_requested.once
  end

  it "raises Unauthorized on 403" do
    stub_any(status: 403)

    expect { adapter.list_events }.to raise_error(Billetto::Unauthorized)
  end

  it "retries a 503 and succeeds" do
    stub = stub_any({ status: 503 }, { status: 200, body: page_one, headers: json_headers })

    expect(adapter.list_events).to be_a(Billetto::Page)
    expect(stub).to have_been_requested.twice
  end

  it "raises Unavailable after repeated 500s" do
    stub = stub_any(status: 500)

    expect { adapter.list_events }.to raise_error(Billetto::Unavailable)
    expect(stub).to have_been_requested.times(4)
  end

  it "raises RateLimited after repeated 429s" do
    stub_any(status: 429)

    expect { adapter.list_events }.to raise_error(Billetto::RateLimited)
  end

  it "raises Unavailable on timeouts" do
    stub_request(:get, url).with(query: hash_including({})).to_timeout

    expect { adapter.list_events }.to raise_error(Billetto::Unavailable)
  end

  it "raises InvalidResponse on broken JSON" do
    stub_any(status: 200, body: "{not json", headers: json_headers)

    expect { adapter.list_events }.to raise_error(Billetto::InvalidResponse)
  end

  it "raises InvalidResponse without a data array" do
    stub_any(status: 200, body: { error: "x" }.to_json, headers: json_headers)

    expect { adapter.list_events }.to raise_error(Billetto::InvalidResponse)
  end

  it "raises InvalidResponse when has_more has no cursor" do
    stub_any(status: 200, body: { data: [], has_more: true }.to_json, headers: json_headers)

    expect { adapter.list_events }.to raise_error(Billetto::InvalidResponse)
  end

  it "never puts the secret in error messages" do
    stub_any(status: 401, body: invalid_credentials, headers: json_headers)

    expect { adapter.list_events }.to raise_error(Billetto::Unauthorized) { |e|
      expect(e.message).not_to include("secret")
    }
  end

  it "raises Billetto::Error on other client errors without retrying" do
    stub = stub_any(status: 404)

    expect { adapter.list_events }.to raise_error(Billetto::Error, /request failed/)
    expect(stub).to have_been_requested.once
  end

  it "ignores a blank cursor" do
    stub_first_page

    expect(adapter.list_events(cursor: "")).to be_a(Billetto::Page)
  end
end
