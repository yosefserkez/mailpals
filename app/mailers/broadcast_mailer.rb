class BroadcastMailer < ApplicationMailer
  helper BroadcastsHelper

  # params: broadcast, user, test (true for an admin's test copy)
  def broadcast
    @broadcast = params[:broadcast]
    @user = params[:user]
    @unsubscribe_url = marketing_unsubscribe_url(@user.generate_token_for(:marketing_unsubscribe), e: nil)

    log_recipient @user
    # A test copy is not one of the broadcast's recipients.
    headers[BROADCAST_HEADER] = @broadcast.id.to_s unless params[:test]

    subject = params[:test] ? "[TEST] #{@broadcast.subject}" : @broadcast.subject
    # Resend forwards only this headers: hash to the recipient.
    mail to: @user.email, subject: subject, headers: {
      "List-Unsubscribe" => "<#{@unsubscribe_url}>",
      "List-Unsubscribe-Post" => "List-Unsubscribe=One-Click"
    }
  end
end
