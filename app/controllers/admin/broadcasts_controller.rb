class Admin::BroadcastsController < AdminController
  include Admin::Paginatable

  CONFIRMATION_WORD = "SEND".freeze

  before_action :set_broadcast, except: %i[index new create recipient_count]
  before_action :require_draft, only: %i[edit update destroy test_send]

  def index
    @broadcasts = paginate(Broadcast.recent.includes(:created_by))
  end

  def show
    @status_counts = @broadcast.status_counts
    scope = @broadcast.recipients.includes(:user).order(:id)
    scope = scope.where(status: params[:status]) if BroadcastRecipient::STATUSES.include?(params[:status])
    @recipients = paginate(scope)
    @recipient_count = @broadcast.recipient_count if @broadcast.draft?
  end

  def new
    @broadcast = Broadcast.new(segment: "all")
  end

  def create
    @broadcast = Broadcast.new(broadcast_params.merge(created_by: current_admin))
    if @broadcast.save
      audit!("broadcast.create", @broadcast, audit_details)
      redirect_to admin_broadcast_path(@broadcast), notice: "Draft saved."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @broadcast.update(broadcast_params)
      audit!("broadcast.update", @broadcast, audit_details)
      redirect_to admin_broadcast_path(@broadcast), notice: "Draft updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    audit!("broadcast.delete", @broadcast, audit_details)
    @broadcast.destroy!
    redirect_to admin_broadcasts_path, notice: "Draft deleted."
  end

  def preview
    @html = BroadcastMailer.with(broadcast: @broadcast, user: current_admin, test: true).broadcast.html_part.body.decoded
  end

  def test_send
    BroadcastMailer.with(broadcast: @broadcast, user: current_admin, test: true).broadcast.deliver_later
    audit!("broadcast.test_send", @broadcast, segment: @broadcast.segment, to: current_admin.email)
    redirect_to admin_broadcast_path(@broadcast), notice: "Test email sent to #{current_admin.email}."
  end

  def deliver
    unless params[:confirmation] == CONFIRMATION_WORD
      return redirect_to admin_broadcast_path(@broadcast), alert: "Type #{CONFIRMATION_WORD} to send."
    end

    count = @broadcast.recipient_count
    if params[:expected_count].to_s != count.to_s
      return redirect_to admin_broadcast_path(@broadcast), alert: "The recipient count is now #{count}. Check it and confirm again."
    end

    if @broadcast.claim_for_sending!
      audit!("broadcast.deliver", @broadcast, audit_details(count))
      BroadcastDeliveryJob.perform_later(@broadcast)
      redirect_to admin_broadcast_path(@broadcast), notice: "Sending to #{count} #{'recipient'.pluralize(count)}."
    else
      redirect_to admin_broadcast_path(@broadcast), alert: "This broadcast is already sending or sent."
    end
  end

  def resume
    if @broadcast.resume!
      audit!("broadcast.resume", @broadcast, segment: @broadcast.segment, pending_count: @broadcast.recipients.pending.count)
      redirect_to admin_broadcast_path(@broadcast), notice: "Resumed. Pending recipients are queued again."
    else
      redirect_to admin_broadcast_path(@broadcast), alert: "Only a sending or failed broadcast can resume."
    end
  end

  # Accepts the compose form's nested fields or plain query params.
  def recipient_count
    source = params[:broadcast].presence || params
    segment = Broadcast::Segment::KEYS.include?(source[:segment]) ? source[:segment] : "all"
    days = source[:segment_days].presence&.to_i
    @count = Broadcast::Segment.users(segment, days: days&.positive? ? days : nil).count
    render partial: "recipient_count", locals: { count: @count }
  end

  private

  def set_broadcast
    @broadcast = Broadcast.find(params[:id])
  end

  def require_draft
    return if @broadcast.draft?

    redirect_to admin_broadcast_path(@broadcast), alert: "Only drafts can be changed."
  end

  def broadcast_params
    params.require(:broadcast).permit(:subject, :body, :segment, :segment_days)
  end

  def audit_details(count = @broadcast.recipient_count)
    { segment: @broadcast.segment, segment_days: @broadcast.segment_days, recipient_count: count }.compact
  end
end
