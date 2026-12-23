# The list/cards switch above the book list. Kept in a cookie rather than on
# the account, so a phone and a computer can each keep their own.
class BookViewsController < ApplicationController
  before_action :authorize

  def update
    cookies.permanent[:book_view] = params[:view] == 'list' ? 'list' : 'cards'
    redirect_back_or_to books_path, status: :see_other
  end
end
