class Identity::EmailVerificationsController < ApplicationController
  skip_before_action :authenticate, only: :show

  before_action :set_user, only: :show

  throttle only: :create, to: 3, within: 1.hour, per: :user

  def show
    @user.update! verified: true, email_confirmed_at: Time.current
    # Back to the page that asked for it, else home, or starting a club for someone new.
    # A link opened in another browser has no page to go back to, but it carries the question pack.
    pack = QuestionPack[params[:questions]]
    fallback = @user.members.exists? && !pack ? clubs_path : new_club_path(questions: pack&.slug)
    redirect_origin_or_to(fallback, notice: "Email verified. Thanks!")
  end

  def create
    send_email_verification
    redirect_to root_path, notice: "I sent a verification link to your email."
  end

  private
    def set_user
      @user = User.find_by_token_for!(:email_verification, params[:sid])
    rescue StandardError
      redirect_to edit_identity_email_path, alert: "That verification link doesn't work. Send a new one below."
    end

    def send_email_verification
      UserMailer.with(user: Current.user, questions: question_pack_on_the_way&.slug).email_verification.deliver_later
    end
end
