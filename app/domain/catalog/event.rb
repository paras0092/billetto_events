# frozen_string_literal: true

module Catalog
  class Event < ApplicationRecord
    self.table_name = "catalog_events"

    URL_FORMAT = /\A#{URI::DEFAULT_PARSER.make_regexp(%w[http https])}\z/

    validates :external_id, presence: true, uniqueness: true
    validates :title, presence: true, length: { maximum: 255 }
    validates :starts_at, presence: true
    validates :url, :image_url, format: { with: URL_FORMAT }, allow_blank: true
    validate :ends_after_start

    scope :upcoming, -> { where("COALESCE(ends_at, starts_at) >= ?", Time.current).order(:starts_at, :id) }

    private

    def ends_after_start
      return if starts_at.blank? || ends_at.blank?

      errors.add(:ends_at, "must be after the start date") if ends_at < starts_at
    end
  end
end
