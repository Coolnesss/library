class User < ApplicationRecord
  has_secure_password

  # The messages are in config/locales, shown under each field.
  validates :email, email: true, uniqueness: true
  validates :name, presence: true
  # Only checked when a password is set, so older, shorter ones keep working.
  validates :password, length: { minimum: 8 }, allow_nil: true

  before_validation :strip_whitespace, on: :create

  # The user a session belongs to, or nil: signed out, deleted, no longer
  # active, or the password has changed since that login.
  def self.from_session(session)
    user = find_by(id: session[:user_id], active: true) if session[:user_id]
    user if user && ActiveSupport::SecurityUtils.secure_compare(session[:login_token].to_s, user.login_token)
  end

  # Changes with the password, which is what ends the logins made before.
  def login_token
    OpenSSL::Digest::SHA256.hexdigest(password_digest)
  end

  def strip_whitespace
    self.name = self.name.strip unless self.name.nil?
    self.email = self.email.strip unless self.email.nil?
  end

end
