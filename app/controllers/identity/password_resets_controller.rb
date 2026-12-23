class Identity::PasswordResetsController < ApplicationController
  skip_before_action :authenticate

  before_action :set_user, only: %i[ edit update ]

  throttle only: :create, to: 5, within: 1.hour, per: :ip

  def new
  end

  def edit
  end

  def create
    # Same response either way, so this form can't be used to find out who has an account.
    @user = User.find_by(email: params[:email])
    send_password_reset_email if @user
    redirect_to sign_in_path, notice: "If an account exists for that email, you'll get an email with a link to reset your password."
  end

  def update
    if @user.update(user_params.merge(verified: true))
      return welcome_in if @invited

      redirect_to sign_in_path, notice: "Password reset. Sign in with your new password."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def set_user
    # Invitation emails carry a longer-lived :invitation token for the same set-password form.
    @user = User.find_by_token_for(:password_reset, params[:sid])
    return if @user

    @user = User.find_by_token_for!(:invitation, params[:sid])
    @invited = true
  rescue StandardError
    redirect_to new_identity_password_reset_path, alert: "That password reset link doesn't work. Request a new one below."
  end

  # They came from an invitation or an invite link and just proved the address is theirs,
  # so asking them to sign in as well would only lose them. A club they asked to join
  # takes them in; one that invited them waits on home for a yes or a no.
  def welcome_in
    joined = @user.accept_join_requests!
    session_record = @user.sessions.create!
    cookies.signed.permanent[:session_token] = { value: session_record.id, httponly: true }
    session.delete(:redirect_path)
    if joined.one?
      redirect_to club_path(joined.first), notice: "You joined the club."
    else
      redirect_to clubs_path, notice: "Welcome to MailPals."
    end
  end

  def user_params
    params.permit(:password, :password_confirmation)
  end

  def send_password_reset_email
    UserMailer.with(user: @user).password_reset.deliver_later
  end

  def send_email_verification(user)
    UserMailer.with(user: user).email_verification.deliver_later if user
  end
end
