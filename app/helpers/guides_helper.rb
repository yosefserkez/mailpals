module GuidesHelper
  # The card under a page of questions leads to a club that uses them: through sign-up for
  # a visitor (RegistrationsController#new), straight to the form for a member.
  def start_with_pack_path(pack)
    current_user ? new_club_path(questions: pack.slug) : sign_up_path(questions: pack.slug)
  end

  # Where people read a pack. The family one is a guide.
  def pack_page_path(pack)
    pack.guide ? guide_path(pack.guide) : question_pack_path(pack)
  end
end
