# Sends a group letter to the person it's for, or a copy to the owner when we can't
# (HonoreeLetter). It can run twice: the letter still goes once.
class LetterJob < ApplicationJob
  include MailLimitRetry
  queue_as :default
  discard_on ActiveJob::DeserializationError

  def perform(issue)
    HonoreeLetter.new(issue).deliver
  end
end
