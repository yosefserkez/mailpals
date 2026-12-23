# We didn't mail a group letter to the person it's for (HonoreeLetter#obstacle), so the
# owner gets a copy to pass on. Email only: the copy is the point.
class LetterNotSentNotification < Notification
  self.policy = :email

  def initialize(owner, issue, reason)
    @owner = owner
    @issue = issue
    @reason = reason.to_sym
  end

  def user
    @owner.user
  end

  def deliverable?
    @owner.active? && @owner.club.active?
  end

  def email
    return LetterMailer.nobody_wrote(@owner, @issue) if @reason == :nobody_wrote

    LetterMailer.to_pass_on(@owner, @issue, @reason)
  end
end
