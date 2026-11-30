# frozen_string_literal: true

require "net/http"
require "json"

namespace :billetto do
  desc "Save real Billetto public events responses to spec/fixtures/billetto"
  task fixtures: :environment do
    base_url = ENV.fetch("BILLETTO_API_BASE_URL").chomp("/")
    key_id = ENV.fetch("BILLETTO_API_KEY_ID")
    secret = ENV.fetch("BILLETTO_API_SECRET")
    dir = Rails.root.join("spec/fixtures/billetto")
    FileUtils.mkdir_p(dir)

    get = lambda do |params, keypair: "#{key_id}:#{secret}"|
      uri = URI("#{base_url}/public/events")
      uri.query = URI.encode_www_form(params)
      request = Net::HTTP::Get.new(uri, "Accept" => "application/json", "Api-Keypair" => keypair)

      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 5, read_timeout: 15) do |http|
        http.request(request)
      end
    end

    save = lambda do |file, params|
      response = get.call(params)
      abort "#{file}: HTTP #{response.code} #{response.body}" unless response.is_a?(Net::HTTPSuccess)
      abort "#{file}: response contains the API secret, not saving" if response.body.include?(secret)

      json = JSON.parse(response.body)
      File.write(dir.join(file), "#{JSON.pretty_generate(json)}\n")
      puts "#{file}: #{json['data'].size} events, has_more=#{json['has_more']}, total=#{json['total']}"
      json
    end

    page1 = save.call("public_events.json", limit: 10)

    if page1["has_more"] && page1["next_url"]
      after = URI.decode_www_form(URI(page1["next_url"]).query.to_s).to_h["after"]
      save.call("public_events_page_2.json", after: after, limit: 10) if after
    end

    wrong = get.call({ limit: 1 }, keypair: "#{key_id}:wrong")
    puts "Wrong key: HTTP #{wrong.code} #{wrong.message}"
    puts wrong.body
  end

  desc "Import public events from Billetto now (runs in this process)"
  task import: :environment do
    totals = Catalog::SyncFromBilletto.new.call
    puts "Billetto import finished: #{totals}"
  end

  desc "Queue a Billetto import on Sidekiq"
  task enqueue_import: :environment do
    ImportEventsJob.perform_later
    puts "ImportEventsJob queued"
  end
end
