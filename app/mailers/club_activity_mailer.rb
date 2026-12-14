class ClubActivityMailer < ApplicationMailer
  def quiet_issue(member, issue, next_issue, issues_left)
    @member = member
    @club = issue.club
    @issue = issue
    @next_issue = next_issue
    @issues_left = issues_left
    @last_call = issues_left == 1
    return unless member_of_club?

    @unsubscribe_token = @member.generate_token_for(:club_unsubscribe)
    subject = @last_call ? "#{@club.title}: last call" : "#{@club.title}: crickets"
    log_recipient @member.user
    mail to: @member.email, from: club_from(@club), subject: subject
  end

  def napping(member)
    @member = member
    @club = member.club
    return unless member_of_club? && @club.paused_for_inactivity?

    @wake_token = @member.generate_token_for(:club_wake)
    @unsubscribe_token = @member.generate_token_for(:club_unsubscribe)
    log_recipient @member.user
    mail to: @member.email, from: club_from(@club), subject: "#{@club.title} is taking a nap"
  end

  def woken(member, waker)
    @member = member
    @club = member.club
    @waker = waker
    return unless member_of_club? && @club.active?

    @unsubscribe_token = @member.generate_token_for(:club_unsubscribe)
    log_recipient @member.user
    mail to: @member.email, from: club_from(@club), subject: "#{@club.title} is awake"
  end

  private

  # The job can run after the member left or before they accepted the invitation.
  def member_of_club?
    Member.exists?(id: @member.id) && @member.active? && @member.club_id == @club.id
  end
end
