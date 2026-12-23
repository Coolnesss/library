# Active Storage's upload endpoint has no login of its own: anyone who could
# load a page could store files in the public bucket. Only the book form uses
# it, so ask for a signed-in user, as the book pages do.
Rails.application.config.to_prepare do
  ActiveStorage::DirectUploadsController.before_action do
    head :unauthorized unless User.from_session(session)
  end
end
