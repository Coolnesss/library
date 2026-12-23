require 'test_helper'

class SessionsTest < ActionDispatch::IntegrationTest
  test "an active user can log in and out" do
    sign_in users(:reader)
    assert_redirected_to root_path

    get books_path
    assert_response :success

    delete logout_path
    get books_path
    assert_redirected_to login_path
  end

  test "the email is matched case-insensitively" do
    post login_path, params: { email: 'Reader@Example.com', password: PASSWORD }
    assert_redirected_to root_path
  end

  test "a user waiting for approval cannot log in" do
    sign_in users(:pending)
    assert_redirected_to login_path
    assert_equal I18n.t('sessions.not_approved', locale: :sd), flash[:notice]

    get books_path
    assert_redirected_to login_path
  end

  test "a wrong password is refused" do
    sign_in users(:reader), password: 'wrong'
    assert_redirected_to login_path

    get books_path
    assert_redirected_to login_path
  end

  test "signing out takes a DELETE, so a prefetched link cannot sign anyone out" do
    sign_in users(:reader)
    get '/logout'
    assert_response :not_found
    get books_path
    assert_response :success
    assert_select 'form[action=?] input[name=_method][value=delete]', logout_path
  end

  test "one address gets 10 login attempts, then even the right password waits" do
    10.times { |i| post login_path, params: { email: "guess#{i}@example.com", password: 'wrong' } }
    sign_in users(:reader)
    assert_redirected_to login_path
    assert_equal I18n.t('sessions.too_many_attempts', locale: :sd), flash[:alert]
    get books_path
    assert_redirected_to login_path

    travel 4.minutes
    sign_in users(:reader)
    assert_redirected_to root_path
  end

  test "one account gets 20 login attempts, whatever addresses they come from" do
    20.times do |i|
      post login_path, params: { email: users(:reader).email, password: 'wrong' }, headers: { 'REMOTE_ADDR' => "203.0.113.#{i}" }
    end
    sign_in users(:reader)
    assert_equal I18n.t('sessions.too_many_attempts', locale: :sd), flash[:alert]

    sign_in users(:admin)
    assert_redirected_to root_path
  end

  test "a login without an email is refused, not an error" do
    post login_path
    assert_redirected_to login_path
  end
end
