require 'test_helper'

class BooksTest < ActionDispatch::IntegrationTest
  setup { sign_in users(:reader) }

  test "book pages need a login" do
    delete logout_path

    get books_path
    assert_redirected_to login_path
    get book_path(books(:sindhi))
    assert_redirected_to login_path
  end

  test "the index lists the newest books first" do
    get books_path
    assert_response :success
    assert_operator response.body.index('Two Nations'), :<, response.body.index('Shah jo Risalo')
  end

  test "the index searches with one box" do
    get books_path, params: { q: 'Shani' }
    assert_includes response.body, 'Two Nations'
    assert_not_includes response.body, 'Shah jo Risalo'
    assert_select "input[name='q'][value='Shani']"
    assert_select '.search-summary', /1 ڪتاب/
  end

  test "the index shows the found books' numbers beside the count" do
    patch locale_path, params: { locale: 'en' }
    get books_path, params: { q: 'Shani' }
    # Singular for one: "1 author", "1 language".
    assert_select '.list-stats dt', 'author'
    assert_select '.list-stats dt', 'language'
  end

  test "the index filters by field, language and tags" do
    get books_path, params: { language: 'English' }
    assert_includes response.body, 'Two Nations'
    assert_not_includes response.body, 'Shah jo Risalo'
    assert_select 'details.search-filters[open]'

    get books_path, params: { tags: ['Poetry'] }
    assert_includes response.body, 'Shah jo Risalo'
    assert_not_includes response.body, 'Two Nations'

    get books_path, params: { author: 'Latif' }
    assert_includes response.body, 'Shah jo Risalo'
    assert_not_includes response.body, 'Two Nations'
  end

  test "each filter shows as a chip that removes only itself" do
    get books_path, params: { q: 'risalo', language: 'Sindhi', tags: ['Poetry'] }
    assert_select '.search-summary .chip', 3
    assert_select '.search-summary a[href=?]', '/books?language=Sindhi&tags%5B%5D=Poetry'
    assert_select '.search-summary a[href=?]', '/books?q=risalo&tags%5B%5D=Poetry'
    assert_select '.search-summary a[href=?]', '/books?language=Sindhi&q=risalo'
  end

  test "the index sorts, and keeps the search when sorting" do
    get books_path, params: { sort: 'year', dir: 'asc' }
    assert_operator response.body.index('Shah jo Risalo'), :<, response.body.index('Two Nations')

    get books_path, params: { q: 'a', sort: 'year', dir: 'asc' }
    assert_select '.book-sort a.active[href=?]', '/books?dir=desc&q=a&sort=year', text: /▲/
    # Sindhi pages sort titles by the Sindhi title.
    assert_select '.book-sort a[href=?]', '/books?dir=asc&q=a&sort=name'
    assert_select "input[type=hidden][name=sort][value=year]"
  end

  test "the index shows cards until the reader picks the list, and keeps the search" do
    get books_path
    assert_select '.book-cards .book-row', 2
    assert_select '.book-view button[aria-pressed=true][aria-label=?]', I18n.t('books.view.cards', locale: :sd)

    patch book_view_path, params: { view: 'list' }, headers: { 'HTTP_REFERER' => books_url(q: 'Shani') }
    assert_redirected_to books_url(q: 'Shani')
    get books_path
    assert_select '.book-list .book-row', 2
    assert_select '.book-cards', 0
    assert_select '.book-view button[aria-pressed=true][aria-label=?]', I18n.t('books.view.list', locale: :sd)

    patch book_view_path, params: { view: 'cards' }
    assert_redirected_to books_url
    get books_path
    assert_select '.book-cards'
  end

  test "only the cards show covers" do
    books(:sindhi).cover.attach(uploaded_cover)
    get books_path
    assert_select '.book-cards img', 2
    assert_select '.book-cards img[src="/missing.png"]', 1

    patch book_view_path, params: { view: 'list' }
    get books_path
    assert_select '.book-list img', 0
  end

  test "old search links do not break the index" do
    get books_path, params: { q: { author_eq: 'Shah Abdul Latif' } }
    assert_response :success
  end

  test "the index shows ten books a page" do
    10.times { |i| Book.create!(name: "ڪتاب #{i}", name_eng: "Filler #{i}", author: 'Someone', year: 2000) }

    get books_path
    assert_not_includes response.body, 'Shah jo Risalo'

    get books_path, params: { page: 2 }
    assert_includes response.body, 'Shah jo Risalo'
  end

  test "a book's page shows both languages and renders Markdown" do
    get book_path(books(:sindhi))
    assert_response :success
    assert_includes response.body, 'Shah jo Risalo'
    assert_includes response.body, 'شاهه جو رسالو'
    assert_includes response.body, '<strong>poems</strong>'
    assert_includes response.body, '<strong>مجموعو</strong>'
    # The page's language comes first.
    assert_operator response.body.index('شاهه جو رسالو'), :<, response.body.index('Shah jo Risalo')
  end

  test "the JSON index lists every book with its tags" do
    get books_path(format: :json)
    books = response.parsed_body
    assert_equal 2, books.size
    assert_equal ['Poetry'], books.find { |b| b['name_eng'] == 'Shah jo Risalo' }['categories']
  end

  test "only admins export the CSV" do
    get books_path(format: :csv)
    assert_redirected_to login_path

    delete logout_path
    sign_in users(:admin)
    get books_path(format: :csv)
    assert_response :success
    assert_equal 'text/csv', response.media_type
    assert_includes response.body, 'Shah jo Risalo'
  end

  test "creating a book stores the file and queues its cover" do
    assert_enqueued_with(job: CreateCoversJob) do
      post books_path, params: { book: book_params.merge(attachment: pdf_upload) }
    end

    book = Book.last
    assert_redirected_to book_path(book)
    assert_equal 'sample.pdf', book.attachment.filename.to_s
    assert_equal file_fixture('sample.pdf').binread, book.attachment.download
  end

  test "a failed create keeps the file for the resubmit" do
    assert_no_difference 'Book.count' do
      post books_path, params: { book: { attachment: pdf_upload } }
    end
    assert_response :unprocessable_entity
    assert_select 'p[data-kept]', /sample\.pdf/
    assert_select '.toast-error', /#{I18n.t('form_errors', locale: :sd)}/

    assert_difference 'Book.count', 1 do
      post books_path, params: { book: book_params.merge(attachment: kept_attachment) }
    end
    assert_equal 'sample.pdf', Book.last.attachment.filename.to_s
    assert_equal file_fixture('sample.pdf').binread, Book.last.attachment.download
  end

  test "a book from the browser's uploads needs no job: the file, cover and page count come as signed ids" do
    assert_no_enqueued_jobs only: CreateCoversJob do
      post books_path, params: { book: book_params.merge(attachment: uploaded('sample.pdf').signed_id,
                                                         cover: uploaded_cover.signed_id, pages: 1) }
    end
    book = Book.last
    assert_redirected_to book_path(book)
    assert book.attachment.attached?
    assert book.cover.attached?
    assert_equal 1, book.pages
  end

  test "a failed create keeps the browser's cover too" do
    post books_path, params: { book: { attachment: uploaded('sample.pdf').signed_id, cover: uploaded_cover.signed_id, pages: 1 } }
    assert_response :unprocessable_entity
    assert_select 'input[type=hidden][name="book[cover]"][data-kept]'
    assert_select 'img[data-cover-preview][src]'
    assert_select 'input[name="book[pages]"][value="1"]'
  end

  test "a new file on an edit drops the old cover and page count unless new ones come" do
    book = books(:english)
    book.cover.attach(uploaded_cover)
    book.update_column(:pages, 99)

    assert_enqueued_with(job: CreateCoversJob) do
      patch book_path(book), params: { book: { attachment: pdf_upload } }
    end
    book.reload
    assert_not book.cover.attached?
    assert_nil book.pages
  end

  test "only admins replace a book's file, cover or page count" do
    book = books(:english)
    book.attachment.attach(uploaded('sample.pdf'))
    book.cover.attach(uploaded_cover)
    book.update_column(:pages, 99)
    file, cover = book.attachment.blob, book.cover.blob
    change = -> { { publisher: 'Someone', attachment: uploaded('sample.pdf').signed_id, cover: uploaded_cover.signed_id, pages: 1 } }

    get edit_book_path(book)
    assert_select 'input[type=file]', 0
    patch book_path(book), params: { book: change.call }
    assert_redirected_to book_path(book)
    book = Book.find(book.id)
    assert_equal ['Someone', file, cover, 99], [book.publisher, book.attachment.blob, book.cover.blob, book.pages]

    # An empty value would remove the file.
    patch book_path(book), params: { book: { attachment: '', cover: '' } }
    book = Book.find(book.id)
    assert_equal [file, cover], [book.attachment.blob, book.cover.blob]

    sign_in users(:admin)
    get edit_book_path(book)
    assert_select 'input[type=file]', 1
    patch book_path(book), params: { book: change.call }
    book = Book.find(book.id)
    assert_not_equal file, book.attachment.blob
    assert_equal 1, book.pages
  end

  test "tags are saved with a new book" do
    post books_path, params: { book: book_params.merge(tag_names: ['', 'Poetry', 'Folk tales']) }
    assert_equal ['Folk tales', 'Poetry'], Book.last.categories.pluck(:name).sort
  end

  test "editing a book's tags adds and removes them" do
    book = books(:sindhi)

    assert_difference 'Category.count', 1 do
      patch book_path(book), params: { book: { publisher: 'Another publisher', tag_names: ['', 'History', 'New tag'] } }
    end
    assert_redirected_to book_path(book)
    assert_equal ['History', 'New tag'], book.reload.categories.pluck(:name).sort
    assert_equal 'Another publisher', book.publisher
  end

  test "replacing the file queues a new cover, other edits don't" do
    book = books(:english)

    assert_no_enqueued_jobs(only: CreateCoversJob) do
      patch book_path(book), params: { book: { publisher: 'Someone' } }
    end
    assert_enqueued_with(job: CreateCoversJob) do
      patch book_path(book), params: { book: { attachment: pdf_upload } }
    end
  end

  test "a book's description cannot smuggle in a script" do
    books(:english).update!(description_eng: "Careful <script>alert(1)</script>", description_sindhi: '')

    get book_path(books(:english))
    assert_response :success
    assert_not_includes response.body, '<script>alert'
    assert_includes response.body, 'Careful'
  end

  test "tags keep the capitals the user typed inside them" do
    post books_path, params: { book: book_params.merge(tag_names: ['Folk Tales']) }

    assert_equal ['Folk tales'], Book.last.categories.pluck(:name)
  end

  test "a failed create does not create the tags" do
    assert_no_difference ['Book.count', 'Category.count'] do
      post books_path, params: { book: { name_eng: 'No Sindhi name', tag_names: ['Brand new tag'] } }
    end
    assert_response :unprocessable_entity
  end

  test "a failed update leaves the tags as they were" do
    book = books(:sindhi)

    assert_no_difference 'Category.count' do
      patch book_path(book), params: { book: { name: '', tag_names: ['', 'Brand new tag'] } }
    end
    assert_response :unprocessable_entity
    assert_equal ['Poetry'], book.reload.categories.pluck(:name)
  end

  test "removing every chip removes every tag" do
    book = books(:sindhi)

    patch book_path(book), params: { book: { tag_names: [''] } }
    assert_empty book.reload.categories
  end

  test "a tag typed in another case reuses the existing one" do
    assert_no_difference 'Category.count' do
      post books_path, params: { book: book_params.merge(tag_names: ['POETRY']) }
    end
    assert_equal ['Poetry'], Book.last.categories.pluck(:name)
  end

  test "the book form renders the chips and the suggestions" do
    get edit_book_path(books(:sindhi))

    assert_select '[data-tag-chips] input[type=hidden][name="book[tag_names][]"][value=""]', 1
    assert_select '[data-tag-chips] .chip input[value="Poetry"]'
    assert_select 'datalist#tag-suggestions option[value="History"]'
  end

  test "only admins delete books" do
    assert_no_difference 'Book.count' do
      delete book_path(books(:english))
    end
    assert_redirected_to login_path

    delete logout_path
    sign_in users(:admin)
    assert_difference 'Book.count', -1 do
      delete book_path(books(:english))
    end
    assert_redirected_to books_url
  end

  private

  def book_params
    { name: 'فڪسچر', name_eng: 'Fixture Title', author: 'Fixture Author', year: 1999 }
  end

  # The signed id of the file a failed save kept, as the form sends it back.
  def kept_attachment
    css_select('input[type=hidden][name="book[attachment]"]').first['value']
  end

  def pdf_upload
    fixture_file_upload('sample.pdf', 'application/pdf')
  end

  # A blob as the browser's direct upload leaves it.
  def uploaded(name, content_type: 'application/pdf')
    ActiveStorage::Blob.create_and_upload!(io: file_fixture(name).open, filename: name, content_type: content_type)
  end

  def uploaded_cover
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("\xFF\xD8\xFF".b), filename: 'cover.jpg', content_type: 'image/jpeg')
  end
end
