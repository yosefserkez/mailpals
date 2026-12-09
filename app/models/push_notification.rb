# A phone nudge for one user. Build one with a named constructor, then deliver_later.
# Nothing is queued when push is off or the user has no device that accepted nudges.
#
# The payload is a Declarative Web Push message (web_push: 8030). Safari 18.4+ shows it
# even when the service worker does not run. Other browsers hand it to the service
# worker, which reads the same fields.
class PushNotification
  include Rails.application.routes.url_helpers

  DECLARATIVE_PUSH = 8030

  attr_reader :user, :payload

  def self.answer_reminder(member, issue)
    when_it_goes_out = ActionController::Base.helpers.distance_of_time_in_words(Time.current, issue.deliver_at)
    new(
      user: member.user,
      title: "✏️ #{issue.club.title}",
      body: "#{issue.title} goes out in #{when_it_goes_out}. Got a minute to answer?",
      kind: :answer,
      issue: issue,
      tag: "issue-#{issue.id}-reminder"
    )
  end

  def self.issue_delivered(member, issue)
    new(
      user: member.user,
      title: "📬 #{issue.club.title}",
      body: "#{issue.title} is here. See what everyone said.",
      kind: :issue,
      issue: issue,
      tag: "issue-#{issue.id}"
    )
  end

  def self.new_comment(comment)
    answer = comment.answer
    new(
      user: answer.member.user,
      title: "💬 #{answer.issue.club.title}",
      body: "#{comment.member.name} commented on your answer: #{comment.content.to_s.squish.truncate(120)}",
      kind: :comment,
      issue: answer.issue,
      comment: comment,
      tag: "comment-#{comment.id}"
    )
  end

  def initialize(user:, title:, body:, kind:, issue:, tag:, comment: nil)
    @user = user
    url = url_for_kind(kind, issue, comment)
    @payload = {
      web_push: DECLARATIVE_PUSH,
      notification: {
        title: title,
        body: body,
        navigate: url,
        tag: tag,
        lang: "en-US",
        dir: "ltr",
        silent: false,
        actions: [ action_for_kind(kind, url) ]
      }
    }
  end

  def deliver_later
    return unless PushSubscription.enabled? && user.push_subscriptions.exists?

    PushDeliveryJob.perform_later(user, payload)
  end

  # Declarative pushes need absolute URLs. Use the same host as email links.
  def default_url_options
    Rails.application.config.action_mailer.default_url_options || {}
  end

  private

  def url_for_kind(kind, issue, comment)
    club = issue.club
    case kind
    when :answer then club_issue_new_reply_url(club, issue, push: "reminder")
    when :issue then club_issue_url(club, issue, push: "issue")
    when :comment
      club_issue_url(club, issue, anchor: "comment_#{comment.id}",
                     params: { answer: comment.answer_id, comment: comment.id, push: "comment" })
    end
  end

  # The button under the nudge (Android and desktop). A tap on the nudge itself goes to the same place.
  def action_for_kind(kind, url)
    title = { answer: "Answer now", issue: "Read it", comment: "Reply" }.fetch(kind)
    { action: kind.to_s, title: title, navigate: url }
  end
end
