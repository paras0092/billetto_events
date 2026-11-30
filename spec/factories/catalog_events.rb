# frozen_string_literal: true

FactoryBot.define do
  factory :catalog_event, class: "Catalog::Event" do
    sequence(:external_id) { |n| "ext-#{n}" }
    sequence(:title) { |n| "Jazz night #{n}" }
    description { "Live jazz in the old town." }
    starts_at { 3.days.from_now }
    ends_at { starts_at + 3.hours }
    image_url { "https://example.com/jazz.jpg" }
    url { "https://billetto.dk/e/jazz-night" }
  end
end
