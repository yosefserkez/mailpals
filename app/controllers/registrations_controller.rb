class RegistrationsController < ApplicationController
  skip_before_action :authenticate
  before_action :set_session, only: :new

  throttle only: :create, to: 5, within: 1.hour, per: :ip
  guard_form only: :create

  def new
    redirect_to clubs_path if Current.user
    @user = User.new
  end

  def create
    # Unverified until the user follows the emailed link, so nobody can claim an address they don't own.
    @user = User.new(user_params.merge(verified: false, **SignupSource.load(session[:came_from]).to_user))

    if DisposableEmail.match?(@user.email)
      flash.now[:alert] = "Please use your everyday email address. Throwaway inboxes can't start or join clubs."
      render :new, status: :unprocessable_entity
    elsif @user.save
      session_record = @user.sessions.create!
      cookies.signed.permanent[:session_token] = { value: session_record.id, httponly: true }

      send_email_verification
      redirect_origin_or_to edit_identity_email_path,
                            notice: "Welcome! I sent a link to #{@user.email}. Verify your email to create or join a club."
    else
      flash.now[:alert] = @user.errors.full_messages.join("<br/>")
      render :new, status: :unprocessable_entity
    end
  end

  private
    def user_params
      params.permit(:email, :password, :password_confirmation, :name, :timezone)
    end

    def send_email_verification
      UserMailer.with(user: @user).email_verification.deliver_later
    end
end
