class SessionsController < ApplicationController
  # Slows down password guessing: from one address, and at one account from
  # many addresses. Every attempt counts, successful ones too.
  rate_limit to: 10, within: 3.minutes, only: :create, name: 'address',
    with: :too_many_attempts
  rate_limit to: 20, within: 1.hour, only: :create, name: 'account',
    by: -> { params[:email].to_s.strip.downcase }, with: :too_many_attempts

  def new
  end

  def create
    user = User.find_by_email(params[:email].to_s.strip.downcase)
    # If the user exists AND the password entered is correct.
    if user && user.authenticate(params[:password]) && user.active?
      # Kept in the browser cookie. This is how we keep the user logged in when
      # they navigate around our website.
      start_session user
      redirect_to '/'
    elsif user && user.authenticate(params[:password])
      redirect_to login_path, notice: t('sessions.not_approved')
    else
      # Used to say nothing, which looked like the page had just reloaded.
      redirect_to login_path, alert: t('sessions.wrong_password')
    end
  end

  def destroy
    reset_session
    redirect_to '/login'
  end

  private

  def too_many_attempts
    redirect_to login_path, alert: t('sessions.too_many_attempts')
  end

end
