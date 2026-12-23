# A phone nudge for one user. Build one with a named constructor, then deliver_later.
# Nothing is queued when push is off or the user has no device that accepted nudges.
#
# The payload is a Declarative Web Push message (web_push: 8030). Safari 18.4+ shows it
# even when the service worker does not run. Other browsers hand it to the service
# worker, which reads the same fields.
class PushNotification
  include Rails.application.routes.url_helpers

  DECLARATIVE_PUSH = 8030

  NETWORK_ERRORS = [ WebPush::Error, Net::OpenTimeout, Net::ReadTimeout, SocketError,
                     SystemCallError, OpenSSL::SSL::SSLError ].freeze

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
      title: issue.club.title,
      doodle: last_day ? "alarm" : "draft",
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
      title: issue.club.title,
      doodle: "letter",
      body: "#{issue.club.one_off? ? "The letter" : issue.title} is here. See what everyone said.",
      kind: :issue,
      issue: issue,
      tag: "issue-#{issue.id}"
    )
  end

  def self.new_comment(comment)
    answer = comment.answer
    new(
      user: answer.member.user,
      title: answer.issue.club.title,
      doodle: "comment",
      body: "#{comment.member.name} commented on your answer: #{comment.content.to_s.squish.truncate(120)}",
      kind: :comment,
      issue: answer.issue,
      comment: comment,
      tag: "comment-#{comment.id}"
    )
  end

  # Nobody answered an issue, so it didn't go out (Club#handle_quiet_issue). The last
  # call warns that one more quiet issue pauses the club. The tap opens home, where the
  # next questions wait.
  def self.quiet_issue(member, issue, issues_left)
    club = issue.club
    body = if issues_left == 1
      "Last call. Nobody answered #{issue.title} either. One more quiet issue and the club takes a nap."
    else
      "Nobody answered #{issue.title}, so no newsletter this time. One answer from anyone keeps it going."
    end
    new(user: member.user, title: club.title, doodle: issues_left == 1 ? "shout_outs" : "crickets", body: body,
        kind: :quiet, tag: "quiet-#{club.id}", url: :home, action: "Answer")
  end

  # The club paused for inactivity. The tap opens the wake-up page, which asks first.
  def self.napping(member)
    club = member.club
    new(user: member.user, title: club.title, doodle: "napping",
        body: "Nobody has answered in a while, so the club is taking a nap. Anyone can wake it up.",
        kind: :napping, tag: "napping-#{club.id}", url: [ :wake, member.generate_token_for(:club_wake) ], action: "Wake it up")
  end

  # Someone woke the club; sent to the people who run it.
  def self.woken(member, waker)
    club = member.club
    new(user: member.user, title: club.title, doodle: "awake", body: "#{waker.display_name} woke the club up. Issues go out again.",
        kind: :woken, tag: "woken-#{club.id}", url: [ :club, club ], action: "Open")
  end

  # A note to a platform admin (AdminAlert), such as every mail provider refusing to send.
  def self.admin_alert(user, title:, body:, url:)
    new(user: user, title: title, doodle: "bell", body: body.squish.truncate(180), kind: :alert,
        tag: "admin-alert", url: url, action: "Open")
  end

  # url and action override the kind's own link and button title.
  def initialize(user:, title:, body:, kind:, tag:, doodle:, issue: nil, comment: nil, nudge: nil, url: nil, action: nil)
    @user = user
    url = case url
    when nil then url_for_kind(kind, issue, comment, nudge)
    when :home then clubs_url
    when Array then url.first == :wake ? club_wakeup_url(url.last) : club_url(url.last)
    else url
    end
    @payload = {
      web_push: DECLARATIVE_PUSH,
      notification: {
        title: title,
        body: body,
        navigate: url,
        icon: doodle_url(doodle),
        tag: tag,
        lang: "en-US",
        dir: "ltr",
        silent: false,
        actions: actions_for_kind(kind, url, action)
      }
    }
    # The service worker reads this for "Not this one" (NudgeDeclinesController).
    @payload[:notification][:data] = { decline_url: decline_nudge_url(token: nudge.generate_token_for(:decline)) } if nudge
  end

  def deliver_later
    return unless deliverable?

    PushDeliveryJob.perform_later(user, payload)
  end

  # Sends now and returns how many of the user's devices the push service took. 0 means
  # it reached nobody (Notifier then sends the email instead).
  def deliver_now
    return 0 unless deliverable?

    self.class.deliver_payload(user, payload)
  end

  def deliverable?
    PushSubscription.enabled? && user.push_subscriptions.exists?
  end

  # Sends one payload to each of the user's devices, with the home screen badge, and
  # drops devices the push service says are gone. Returns how many took it.
  def self.deliver_payload(user, payload)
    # Declarative Web Push wants the badge as a string inside the notification.
    notification = payload.fetch(:notification).merge(app_badge: user.issues_awaiting_answer.count.to_s)
    payload = payload.merge(notification: notification)

    user.push_subscriptions.to_a.count do |subscription|
      subscription.deliver(payload)
      true
    rescue WebPush::ExpiredSubscription, WebPush::InvalidSubscription
      subscription.destroy
      false
    rescue *NETWORK_ERRORS => error
      Rails.logger.warn("[push] #{error.class} for subscription #{subscription.id}: #{error.message}")
      false
    end
  end

  # Declarative pushes need absolute URLs. Use the same host as email links.
  def default_url_options
    Rails.application.config.action_mailer.default_url_options || {}
  end

  private

  # The push's picture: our doodle on a paper tile (public/icons/doodles, made by
  # script/doodle_pngs.js). Android and desktop show it; iOS shows the app icon. Titles
  # carry no emoji (COPY.md): the club name, then the line.
  def doodle_url(name)
    "#{root_url.chomp("/")}/icons/doodles/#{name}.png"
  end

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
  def actions_for_kind(kind, url, title = nil)
    case kind
    when :nudge
      [ { action: "answer", title: "Answer", navigate: url }, { action: "decline", title: "Not this one", navigate: url } ]
    else
      [ { action: kind.to_s, title: title || { issue: "Read it", comment: "Reply" }.fetch(kind), navigate: url } ]
    end
  end
end
