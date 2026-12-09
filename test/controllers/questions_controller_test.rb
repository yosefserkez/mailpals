require "test_helper"

class QuestionsControllerTest < ActionDispatch::IntegrationTest
  admin_emails "admin@example.com"

  setup do
    @user = create_user
    @club = create_club(owner: @user)
  end

  test "club question index redirects to the admin question bank, which turns non-admins away" do
    sign_in_as @user

    get club_questions_path(@club)
    assert_redirected_to admin_questions_path

    follow_redirect!
    assert_redirected_to root_path
  end

  test "no writable club-nested question route exists" do
    %w[post patch put delete].each do |verb|
      path = verb == "post" ? "/clubs/#{@club.id}/questions" : "/clubs/#{@club.id}/questions/1"
      assert_raises(ActionController::RoutingError, "#{verb} #{path} should not route") do
        Rails.application.routes.recognize_path(path, method: verb)
      end
    end
  end

  test "random question still works for a club member" do
    Question.create!(prompt: "Favorite song?", category: "music", asked_by: "MailPals")
    sign_in_as @user

    get random_question_club_path(@club)
    assert_response :success
    assert_equal "Favorite song?", response.parsed_body["prompt"]
  end
end
