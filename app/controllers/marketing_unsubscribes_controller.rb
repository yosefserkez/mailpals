# Public one-click unsubscribe from marketing broadcasts. No sign-in needed.
# The POST also serves RFC 8058 List-Unsubscribe-Post, which mail clients send
# without a CSRF token.
class MarketingUnsubscribesController < ApplicationController
  skip_before_action :authenticate
  skip_forgery_protection only: :create
  before_action :set_user

  def show
  end

  def create
    @user.update!(marketing_opted_out_at: Time.current) unless @user.marketing_opted_out?
    @unsubscribed = true
    render :show
  end

  private

  def set_user
    @user = User.find_by_token_for(:marketing_unsubscribe, params[:token])
    render :invalid, status: :not_found unless @user
  end
end
