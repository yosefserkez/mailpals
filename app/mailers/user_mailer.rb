class UserMailer < ApplicationMailer
  def password_reset
    @user = params[:user]
    @signed_id = @user.generate_token_for(:password_reset)

    log_recipient @user
    mail to: @user.email, subject: "Reset your password"
  end

  def email_verification
    @user = params[:user]
    @signed_id = @user.generate_token_for(:email_verification)

    log_recipient @user
    mail to: @user.email, subject: "Verify your email"
  end

  def invitation_instructions
    @user = params[:member].user
    @club = params[:club]
    @inviter = params[:inviter]
    @unsubscribe_token = params[:member].generate_token_for(:club_unsubscribe)
    @signed_id = @user.generate_token_for(:invitation)

    log_recipient @user
    # Fixed subject: club titles are user text, so keep them out of the subject line.
    mail(to: @user.email, subject: "You've been invited to a club on Mailpals")
  end
end
