class PagesController < ApplicationController
  include SearchIndexable

  skip_before_action :authenticate
  before_action :set_session

  def landing
  end

  # What a group letter is (GroupLetter), for people who search.
  def group_letter
  end
end
