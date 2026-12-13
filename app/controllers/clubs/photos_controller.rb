# The club's photo wall: every photo from its sent issues, newest issue first.
module Clubs
  class PhotosController < ApplicationController
    layout "club"
    PER_PAGE = 48

    def index
      @club = Club.find(params[:club_id])
      authorize! @club, to: :show?
      @page = [ params[:page].to_i, 1 ].max
      photos = Scrapbook.new(@club, @club.membership(current_user)).photos
                        .offset((@page - 1) * PER_PAGE).limit(PER_PAGE + 1).to_a
      @more = photos.size > PER_PAGE
      @photos = photos.first(PER_PAGE)
    end
  end
end
