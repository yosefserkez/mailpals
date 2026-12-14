# Keeps scripts off the forms that reach other people or make things: sign-up, starting a
# club and inviting. Two checks, no third party:
#
# - A honeypot: a text field people never see (`form_guard_fields`), which bots that fill
#   every field fill in.
# - A clock: the form carries a signed "loaded at" time, and a post that comes back in
#   under MIN_SECONDS, or without it, isn't a person typing.
#
# Use `guard_form only: :create` in a controller and `<%= form_guard_fields %>` in its form.
# A refused post gets the form again with a note; nothing is saved.
module FormGuard
  extend ActiveSupport::Concern

  HONEYPOT = :favorite_color
  STARTED = :form_started
  MIN_SECONDS = 2
  # A page left open longer than this gets a fresh form: fine for people, useless to replay.
  MAX_AGE = 1.day

  def self.verifier
    Rails.application.message_verifier("form_guard")
  end

  def self.token(at = Time.current)
    verifier.generate(at.to_f, expires_in: MAX_AGE)
  end

  # True for a post a person could have sent.
  def self.pass?(params)
    return false if params[HONEYPOT].present?

    started = verifier.verified(params[STARTED].to_s)
    started.present? && Time.current.to_f - started.to_f >= MIN_SECONDS
  rescue ActiveSupport::MessageVerifier::InvalidSignature
    false
  end

  class_methods do
    def guard_form(only:)
      before_action :check_form_guard, only: only
    end
  end

  private

  def check_form_guard
    return if FormGuard.pass?(params)

    Rails.logger.warn("[form_guard] refused #{controller_name}##{action_name} from #{request.remote_ip}")
    message = "That was quicker than we expected. Please try again."
    respond_to do |format|
      format.turbo_stream do
        flash.now[:alert] = message
        render turbo_stream: turbo_stream.update("flash", partial: "shared/toast"), status: :unprocessable_entity
      end
      format.any { redirect_back_or_to root_path, alert: message, status: :see_other }
    end
  end
end
