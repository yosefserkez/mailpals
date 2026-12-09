module SessionTestHelper
  TEST_PASSWORD = "password123"

  def sign_in_as(user)
    post "/sign_in", params: { email: user.email, password: TEST_PASSWORD }
    assert_response :redirect
    user
  end
end
