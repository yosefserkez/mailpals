# How many clubs one person can own. Everyone starts with STARTER; once one of their
# clubs is proven (Club#proven?: people accepted and wrote in), they get PROVEN. Past
# that, they write to us and an admin sets users.club_limit. Paused clubs count. People
# who already own more keep them: the limit only stops new ones.
module ClubLimits
  STARTER = 3
  PROVEN = 10

  # A proven club has at least this many accepted members besides the owner, and at
  # least one sent issue with real answers from this many people.
  PROVEN_MEMBERS = 2
  PROVEN_WRITERS = 2

  def self.allowance(user)
    user.club_limit || (user.proven_clubs? ? PROVEN : STARTER)
  end
end
