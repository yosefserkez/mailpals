require "test_helper"

class AnswerLinkTest < ActiveSupport::TestCase
  setup do
    @club = create_club(owner: users(:alice))
    @bob = add_member(@club, users(:bob))
    @issue = current_issue_for(@club)
  end

  test "a fresh token resolves to its member and issue" do
    link = AnswerLink.resolve(AnswerLink.token_for(@bob, @issue))
    assert link.valid?
    assert_equal @bob, link.member
    assert_equal @issue, link.issue
  end

  test "the token is safe to put in a URL path" do
    assert_match(/\A[A-Za-z0-9_\-=.]+\z/, AnswerLink.token_for(@bob, @issue))
  end

  test "a tampered token is invalid" do
    token = AnswerLink.token_for(@bob, @issue)
    link = AnswerLink.resolve(token.reverse)
    assert_not link.valid?
    assert_equal :invalid, link.reason
  end

  test "a token signed for another purpose is invalid" do
    other = Rails.application.message_verifier(:club_wake).generate([ @bob.id, @issue.id ])
    assert_equal :invalid, AnswerLink.resolve(other).reason
  end

  test "the link dies when the issue goes out" do
    token = AnswerLink.token_for(@bob, @issue)
    @issue.update_column(:sent_at, Time.current)
    assert_equal :sent, AnswerLink.resolve(token).reason
  end

  test "the link dies when the member leaves" do
    token = AnswerLink.token_for(@bob, @issue)
    @bob.destroy!
    assert_equal :member_gone, AnswerLink.resolve(token).reason
  end

  test "the link dies for a member who never accepted" do
    token = AnswerLink.token_for(@bob, @issue)
    @bob.update_column(:activated_at, nil)
    assert_equal :member_gone, AnswerLink.resolve(token).reason
  end

  test "the link dies when the club pauses" do
    token = AnswerLink.token_for(@bob, @issue)
    @club.update!(active: false)
    assert_not AnswerLink.resolve(token).valid?
  end

  test "a token for an issue in another club is invalid" do
    other_issue = current_issue_for(create_club(owner: users(:carol)))
    token = AnswerLink.token_for(@bob, other_issue)
    assert_equal :issue_gone, AnswerLink.resolve(token).reason
  end
end
