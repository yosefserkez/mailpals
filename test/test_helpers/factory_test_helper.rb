module FactoryTestHelper
  def create_user(email: "user#{SecureRandom.hex(4)}@example.com", name: "Test User", **attrs)
    User.create!(email: email, name: name, password: SessionTestHelper::TEST_PASSWORD, verified: true, **attrs)
  end

  def create_admin(email: "admin@example.com")
    create_user(email: email, name: "Admin", email_confirmed_at: Time.current)
  end

  def create_club(owner: create_user, title: "Book Club", **attrs)
    club = Club.create!(title: title, **attrs)
    club.members.create!(user: owner, role: :owner, activated_at: Time.current)
    club
  end

  def add_member(club, user: create_user, role: :member, active: true)
    club.members.create!(user: user, role: role, activated_at: (Time.current if active))
  end
end
