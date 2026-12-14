module ApplicationHelper
  include TextFormattingHelper

  def current_user
    Current.user
  end


  def component(name, locals = {}, &block)
    render "shared/components/#{name}", locals, &block
  end

  def toast_class_for(flash_type)
    case flash_type.to_sym
    when :error, :alert then "border-l-danger"
    when :success, :notice then "border-l-action"
    else "border-l-ink/40"
    end
  end

  def hide_footer
    @hide_footer = true
  end

  # Read once per page: the handoff banner shows on the first page after the email link.
  def app_handoff
    return @app_handoff if defined?(@app_handoff)

    @app_handoff = session.delete(:app_handoff)
  end

  def issues_awaiting_answer
    @issues_awaiting_answer ||= current_user ? current_user.issues_awaiting_answer.to_a : []
  end
end
