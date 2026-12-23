require 'test_helper'

class DirectUploadsTest < ActionDispatch::IntegrationTest
  test "a signed-out visitor cannot start an upload" do
    assert_no_difference('ActiveStorage::Blob.count') { start_upload }
    assert_response :unauthorized
  end

  test "a signed-in user can" do
    sign_in users(:reader)
    assert_difference('ActiveStorage::Blob.count', 1) { start_upload }
    assert_response :success
    assert response.parsed_body['direct_upload']['url']
  end

  test "a user who is no longer active cannot" do
    sign_in users(:reader)
    users(:reader).update_column(:active, false)
    start_upload
    assert_response :unauthorized
  end

  private

  def start_upload
    post rails_direct_uploads_path, as: :json,
      params: { blob: { filename: 'book.pdf', byte_size: 5, checksum: 'XUFAKrxLKna5cZ2REBfFkg==', content_type: 'application/pdf' } }
  end
end
