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

  # One question, as the question itself (NudgePlanner picks it). The tap opens home on
  # that question. The tag is the same for every answer nudge, so a new one replaces an
  # unread older one instead of stacking up.
  def self.answer_nudge(nudge, last_day: false)
    question = nudge.issue_question
    issue = question.issue
    line = question.section == "questions" ? question.prompt : "#{I18n.t("clubs.sections.#{question.section}.title")}: #{question.prompt}"
    if last_day
      line = "Goes out in #{ActionController::Base.helpers.distance_of_time_in_words(Time.current, issue.deliver_at)}. #{line}"
    end
    new(
      user: nudge.user,
      title: "#{last_day ? "⏰" : "✏️"} #{issue.club.title}",
      body: line.squish.truncate(180),
      kind: :nudge,
      issue: issue,
      nudge: nudge,
      tag: "answer-nudge"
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

  def initialize(user:, title:, body:, kind:, issue:, tag:, comment: nil, nudge: nil)
    @user = user
    url = url_for_kind(kind, issue, comment, nudge)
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
        actions: actions_for_kind(kind, url)
      }
    }
    # The service worker reads this for "Not this one" (NudgeDeclinesController).
    @payload[:notification][:data] = { decline_url: decline_nudge_url(token: nudge.generate_token_for(:decline)) } if nudge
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

  def url_for_kind(kind, issue, comment, nudge)
    club = issue.club
    case kind
    when :nudge then clubs_url(question: nudge.issue_question_id, push: "answer", n: nudge.id)
    when :issue then club_issue_url(club, issue, push: "issue")
    when :comment
      club_issue_url(club, issue, anchor: "comment_#{comment.id}",
                     params: { answer: comment.answer_id, comment: comment.id, push: "comment" })
    end
  end

  # The buttons under the nudge (Android and desktop). A tap on the nudge itself goes to
  # the same place. Declarative Web Push actions can only open a URL, so "Not this one"
  # opens the question too; where the service worker runs, it turns the question down
  # without opening anything (data.decline_url).
  def actions_for_kind(kind, url)
    case kind
    when :nudge
      [ { action: "answer", title: "Answer", navigate: url }, { action: "decline", title: "Not this one", navigate: url } ]
    else
      [ { action: kind.to_s, title: { issue: "Read it", comment: "Reply" }.fetch(kind), navigate: url } ]
    end
  end
end
