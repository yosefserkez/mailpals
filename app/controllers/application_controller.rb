class ApplicationController < ActionController::Base
  include FormGuard

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  # allow_browser versions: :modern
  before_action :set_current_request_details
  before_action :remember_signup_source, if: -> { request.get? && request.format.html? }
  before_action :record_email_click, if: -> { params[:e].present? && request.get? && request.format.html? }
  before_action :capture_app_handoff, if: -> { params[:h].present? && request.get? && request.format.html? }
  before_action :authenticate
  before_action :record_push_tap, if: -> { params[:push].present? && request.get? && request.format.html? && current_user }
  around_action :set_time_zone, if: :current_user

  attr_reader :current_user, :current_session

  # Wraps Rails' rate_limit: responds 429, and keeps a separate counter per action
  # (rate_limit shares one counter per controller unless each limit has a name).
  # per: :ip counts by remote IP. per: :user counts by signed-in user, else by IP.
  def self.throttle(only:, to:, within:, per: :ip)
    by = per == :user ? -> { Current.user&.id&.to_s || request.remote_ip } : -> { request.remote_ip }
    rate_limit to: to, within: within, only: only, by: by, name: "#{Array(only).join('-')}-#{per}",
               store: Rails.cache, with: -> { render_too_many_requests }
  end

  def current_user
    Current.user
  end

  def render_flash
    render turbo_stream: turbo_stream.update("flash", partial: "shared/toast")
  end

  def redirect_origin_or_to(fallback, **options)
    path = session[:redirect_path] || fallback
    session.delete(:redirect_path)
    redirect_to path, options
  end

  rescue_from ActionPolicy::Unauthorized do |ex|
    redirect_back_or_to root_path, allow_other_host: false, alert: "You can't do that here. Ask the club owner if you need access."
  end

  private

  # The first page a signed-out visitor opens says where they came from (SignupSource).
  # RegistrationsController saves it on the user.
  def remember_signup_source
    return if session[:came_from] || cookies.signed[:session_token]

    session[:came_from] = SignupSource.from(request).to_session
  end

  # An email link with a handoff token (see AppHandoff). Keep it in the session cookie
  # for the page to use, and drop it from the address bar. Nothing is stored on the
  # server: GET requests never change state, and mail scanners open links.
  def capture_app_handoff
    path = request.path
    query = request.query_parameters.except("h", "e").to_query
    path = "#{path}?#{query}" if query.present?
    session[:app_handoff] = { "token" => params[:h].to_s.first(500), "path" => path }
    redirect_to path
  end

  # A click on a link in an email (see ApplicationMailer#url_options). Count it, then
  # drop ?e= from the address bar. A handoff link (?h=) redirects next and drops both.
  def record_email_click
    SentEmail.record_click(params[:e])
    return if params[:h].present?

    query = request.query_parameters.except("e").to_query
    redirect_to query.present? ? "#{request.path}?#{query}" : request.path
  end

  # A tap on a phone nudge (see PushNotification). Count it once, then drop ?push= from
  # the address bar so a reload does not count again. A reminder tap is remembered so the
  # answer it leads to can be counted too (AnswersController#create).
  PUSH_TAPS = { "reminder" => "push_reminder_opened", "issue" => "push_issue_opened",
                "comment" => "push_comment_opened" }.freeze

  def record_push_tap
    record_nudge_tap if params[:push] == "answer"
    name = PUSH_TAPS[params[:push].to_s]
    issue = Issue.where(club_id: params[:club_id]).find_by(id: params[:issue_id] || params[:id]) if params[:club_id]
    if name && issue
      AnalyticsEvent.record(name, user: current_user, issue: issue)
      session[:push_reminder_issue_id] = issue.id if params[:push] == "reminder"
    end
    query = request.query_parameters.except("push", "n").to_query
    redirect_to query.present? ? "#{request.path}?#{query}" : request.path
  end

  # A tap on an answer nudge (NudgePlanner): the planner learns from opens. Only the
  # user's own nudge counts. The answer it leads to is counted in UpNextController.
  def record_nudge_tap
    nudge = current_user.nudges.find_by(id: params[:n])
    return unless nudge

    nudge.open!
    AnalyticsEvent.record("push_nudge_opened", member: nudge.member, issue: nudge.issue_question.issue)
    session[:push_nudge_question_id] = nudge.issue_question_id
  end

  def render_too_many_requests
    render plain: "Too many requests. Wait a few minutes and try again.", status: :too_many_requests
  end

  # Club creation, inviting and joining need a verified email.
  def require_verified_email
    return if Current.user&.verified?

    # The verify link brings them back here (Identity::EmailVerificationsController#show),
    # so someone who signed up to join or start a club doesn't lose their place.
    session[:redirect_path] = request.fullpath if request.request_method.in?(%w[GET HEAD])
    redirect_to edit_identity_email_path,
                alert: "Verify your email to continue. Use the link I emailed you, or send a new one below."
  end

  def authenticate
    if set_session
      Current.session
    else
      session[:redirect_path] = request.fullpath unless session_path?
      record_answer_sign_in_wall
      redirect_to sign_in_path
    end
  end

  # The pack in the new club form someone is on their way to. The verify link carries it,
  # because people often open that link in another browser, without this session.
  def question_pack_on_the_way
    QuestionPack[session[:redirect_path].to_s[/[?&]questions=([a-z-]+)/, 1]]
  end

  def record_answer_sign_in_wall
    return unless controller_name == "answers" && action_name.in?(%w[new edit])

    AnalyticsEvent.record("answer_sign_in_wall", issue: Issue.find_by(id: params[:issue_id]))
  end

  def set_session
    Current.session = Session.find_by_id(cookies.signed[:session_token])
  end

  def set_current_request_details
    Current.user_agent = request.user_agent
    Current.ip_address = request.ip
  end

  def session_path?
    request.path == sign_in_path || request.path == sign_up_path
  end

  private

  def set_time_zone(&block)
    timezone = Current.user&.timezone || request.headers["HTTP_TIME_ZONE"] || "Eastern Time (US & Canada)"
    Time.use_zone(timezone, &block)
  end
end
