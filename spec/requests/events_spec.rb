# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Events page", type: :request do
  def select_count
    count = 0
    counter = lambda do |*, payload|
      next if payload[:name] == "SCHEMA" || payload[:cached]

      count += 1 if payload[:sql].start_with?("SELECT")
    end
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end

  def listed_events = response.body.scan('<li id="catalog_event_').size

  it "is the home page" do
    get root_path

    expect(response).to have_http_status(:ok)
  end

  it "lists upcoming events with title, date and image" do
    event = create(:catalog_event)

    get root_path

    expect(response.body).to include(event.title)
    expect(response.body).to include(I18n.l(event.starts_at, format: :long))
    expect(response.body).to include(event.image_url)
  end

  it "hides events that have finished" do
    travel_to Time.zone.parse("2027-01-10 12:00") do
      create(:catalog_event, title: "Finished", starts_at: 3.days.ago, ends_at: 1.day.ago)
      create(:catalog_event, title: "Coming up", starts_at: 1.day.from_now)

      get root_path

      expect(response.body).to include("Coming up")
      expect(response.body).not_to include("Finished")
    end
  end

  it "lists events by start date" do
    create(:catalog_event, title: "Later", starts_at: 5.days.from_now)
    create(:catalog_event, title: "Sooner", starts_at: 1.day.from_now)

    get root_path

    expect(response.body.index("Sooner")).to be < response.body.index("Later")
  end

  it "shows a message when there are no events" do
    get root_path

    expect(response.body).to include("No upcoming events yet")
  end

  it "pages the list" do
    1.upto(21) { |i| create(:catalog_event, title: format("Event %02d", i), starts_at: i.days.from_now) }

    get root_path
    expect(listed_events).to eq(20)
    expect(response.body).to include("Next")
    expect(response.body).not_to include("Event 21")

    get root_path(page: 2)
    expect(listed_events).to eq(1)
    expect(response.body).to include("Event 21", "Previous")
    expect(response.body).not_to include("Next")
  end

  it "shows a message past the last page" do
    create(:catalog_event)

    get root_path(page: 5)

    expect(response.body).to include("No more events", "Previous")
  end

  it "ignores invalid page numbers" do
    create(:catalog_event)

    [ "abc", "-3", "99999999999999999999" ].each do |page|
      get root_path(page: page)
      expect(response).to have_http_status(:ok)
    end

    get root_path, params: { page: [ "1" ] }
    expect(response).to have_http_status(:ok)
  end

  it "escapes HTML from Billetto" do
    create(:catalog_event, title: "<script>alert(1)</script>", description: "<img src=x onerror=alert(2)>")

    get root_path

    expect(response.body).not_to include("<script>alert(1)</script>")
    expect(response.body).not_to include("<img src=x onerror")
    expect(response.body).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
  end

  it "links to Billetto safely" do
    create(:catalog_event)

    get root_path

    expect(response.body).to include('rel="noopener noreferrer"')
  end

  it "uses the same number of queries for 1 or 20 events" do
    create(:catalog_event)
    one = select_count { get root_path }

    create_list(:catalog_event, 19)
    twenty = select_count { get root_path }

    expect(twenty).to eq(one)
  end

  describe "votes" do
    let(:event) { create(:catalog_event) }

    def event_html
      response.body[%r{<li id="#{ActionView::RecordIdentifier.dom_id(event)}".*?</li>}m]
    end

    it "shows the counts for an event" do
      Voting::EventVoteCount.create!(event: event, likes: 3, dislikes: 1)

      get root_path

      expect(event_html).to include("Like #{event.title} (3 likes)", "Dislike #{event.title} (1 dislike)")
      expect(event_html.scan(%r{<span class="vote-count">(\d+)</span>}).flatten).to eq(%w[ 3 1 ])
    end

    it "shows 0 and 0 for an event without votes" do
      event

      get root_path

      expect(event_html.scan(%r{<span class="vote-count">(\d+)</span>}).flatten).to eq(%w[ 0 0 ])
    end

    it "posts the buttons to the vote URLs" do
      event

      get root_path

      expect(event_html).to include(
        %(action="#{event_vote_path(event, direction: "up")}"),
        %(action="#{event_vote_path(event, direction: "down")}")
      )
    end

    it "uses POST forms, never links" do
      event

      get root_path

      expect(event_html.scan('<form class="vote-form" method="post"').size).to eq(2)
      expect(event_html).not_to include(%(<a href="#{event_vote_path(event, direction: "up")}"))
    end

    it "gives the buttons accessible labels" do
      Voting::EventVoteCount.create!(event: event, likes: 3, dislikes: 1)

      get root_path

      expect(event_html).to include(%(aria-label="Like #{event.title} (3 likes)"))
    end

    it "escapes the event title in the labels" do
      create(:catalog_event, title: %(A "quoted" <b>show</b>))

      get root_path

      expect(response.body).to include("Like A &quot;quoted&quot; &lt;b&gt;show&lt;/b&gt;")
    end

    it "loads the counts for the whole page in one query" do
      create_list(:catalog_event, 3).each { |e| Voting::EventVoteCount.create!(event: e, likes: 1) }
      queries = []
      callback = lambda do |*, payload|
        next if payload[:name] == "SCHEMA" || payload[:cached]

        queries << payload[:sql] if payload[:sql].include?("voting_event_vote_counts")
      end

      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { get events_path }

      expect(queries.size).to eq(1)
    end

    it "shows the new count after a signed-in user votes" do
      sign_in_as("user_1")

      post event_vote_path(event, direction: "up"), headers: { "HTTP_REFERER" => root_url }
      follow_redirect!

      expect(event_html).to include("(1 like)")
    end

    it "keeps the scroll position with Turbo morphing" do
      get root_path

      expect(response.body).to include('name="turbo-refresh-method" content="morph"')
      expect(response.body).to include('name="turbo-refresh-scroll" content="preserve"')
    end
  end
end
