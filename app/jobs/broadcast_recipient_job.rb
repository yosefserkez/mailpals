# Sends one broadcast copy. The row claim (pending -> sending) makes duplicate
# jobs no-ops. Only rate-limit errors are retried: Resend accepted nothing, so
# the row goes back to pending. Any other error may mean Resend accepted the
# message, so the row is marked failed and never retried.
class BroadcastRecipientJob < ApplicationJob
  MAX_ATTEMPTS = 5

  queue_as :default
  limits_concurrency to: 2, key: ->(*) { "resend-broadcast" }

  retry_on Resend::Error::RateLimitExceededError, wait: :polynomially_longer, attempts: MAX_ATTEMPTS do |job, error|
    job.give_up(error)
  end

  def perform(recipient_id)
    recipient = BroadcastRecipient.find_by(id: recipient_id)
    return unless recipient&.claim!

    deliver(recipient)
  ensure
    recipient&.broadcast&.finalize!
  end

  def give_up(error)
    recipient = BroadcastRecipient.find_by(id: arguments.first)
    return unless recipient

    recipient.mark_failed!(error.message, from: "pending")
    recipient.broadcast.finalize!
  end

  private

  def deliver(recipient)
    if recipient.user.marketing_opted_out?
      recipient.mark_skipped!
      return
    end

    begin
      BroadcastMailer.with(broadcast: recipient.broadcast, user: recipient.user).broadcast.deliver_now
    rescue Resend::Error::RateLimitExceededError
      recipient.release!
      raise
    rescue StandardError => e
      Rails.logger.error("Broadcast #{recipient.broadcast_id} to user #{recipient.user_id} failed: #{e.class}: #{e.message}")
      recipient.mark_failed!(e.message)
      return
    end

    recipient.mark_sent!
  end
end
