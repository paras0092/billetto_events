# frozen_string_literal: true

class EventsController < ApplicationController
  PER_PAGE = 20
  MAX_PAGE = 10_000

  def index
    @page = params[:page].to_s.to_i.clamp(1, MAX_PAGE)
    rows = Catalog::Event.upcoming.offset((@page - 1) * PER_PAGE).limit(PER_PAGE + 1).to_a

    @next_page = @page + 1 if rows.size > PER_PAGE
    @events = rows.first(PER_PAGE)
  end
end
