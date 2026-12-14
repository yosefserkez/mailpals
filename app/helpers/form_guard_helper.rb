module FormGuardHelper
  # The hidden fields FormGuard checks. The honeypot is off screen, out of the tab order
  # and hidden from screen readers, so only a script fills it.
  def form_guard_fields
    safe_join([
      hidden_field_tag(FormGuard::STARTED, FormGuard.token, id: nil),
      tag.div(class: "sr-only", aria: { hidden: true }) do
        label_tag(nil, "Leave this empty", for: nil) + text_field_tag(FormGuard::HONEYPOT, nil, id: nil, tabindex: -1, autocomplete: "off")
      end
    ])
  end
end
