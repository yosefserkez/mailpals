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
      redirect_to sign_in_path, notice: "Password reset. Sign in with your new password."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def set_user
    # Invitation emails carry a longer-lived :invitation token for the same set-password form.
    @user = User.find_by_token_for(:password_reset, params[:sid]) || User.find_by_token_for!(:invitation, params[:sid])
  rescue StandardError
    redirect_to new_identity_password_reset_path, alert: "That password reset link doesn't work. Request a new one below."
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
