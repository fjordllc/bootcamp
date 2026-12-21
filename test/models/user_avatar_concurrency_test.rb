# frozen_string_literal: true

require 'test_helper'

class UserAvatarConcurrencyTest < ActiveSupport::TestCase
  BARRIER_TIMEOUT = 10

  # ワーカースレッドが互いのcommit済みレコードを参照できるよう、テスト全体のトランザクションは使わない。
  self.use_transactional_tests = false
  self.fixture_table_names = []

  setup do
    @forced_key = 'a' * ActiveStorage::Blob::MINIMUM_TOKEN_LENGTH
    course = Course.create!(title: 'avatar concurrency test', description: 'test')
    @course_id = course.id
    user = User.create!(
      login_name: "avatar-race-#{SecureRandom.hex(4)}",
      email: "avatar-race-#{SecureRandom.hex(4)}@example.com",
      name: 'Avatar Race',
      name_kana: 'アバター レース',
      description: 'avatar concurrency test',
      password: 'testtest',
      password_confirmation: 'testtest',
      course:,
      job: :student,
      os: :mac
    )
    @user_id = user.id
    user.avatar.attach(
      io: Rails.root.join('test/fixtures/files/users-avatars-default.jpg').open('rb'),
      filename: 'avatar-race.jpg',
      content_type: 'image/jpeg'
    )
    @original_blob_id = user.avatar.blob.id
    # variantの処理を先に済ませ、競合するblob作成と添付だけを再現できるようにする。
    processed_avatar_variant(user)
  end

  teardown do
    cleanup_avatar_storage
    User.find_by(id: @user_id)&.destroy!
    Course.find_by(id: @course_id)&.destroy!
  end

  test 'concurrent first conversion reuses the winning blob and keeps the outer transaction usable' do
    # 先行リクエストが変換済みblobだけ作成した状態にし、添付は2つのワーカーで競わせる。
    create_competing_custom_avatar_blob(User.find(@user_id), @forced_key)

    results = convert_avatar_concurrently(@user_id, @forced_key)

    urls, sql_results, original_blob_ids, attachment_ids = results.transpose
    assert_equal [1, 1], sql_results
    assert_equal [@original_blob_id, @original_blob_id], original_blob_ids

    user = User.find(@user_id)
    saved_avatar = user.avatar
    returned_blob_urls = urls.map { |url| url.split('?v=', 2).first }
    assert_equal [saved_avatar.url, saved_avatar.url], returned_blob_urls
    assert_equal @forced_key, saved_avatar.blob.key
    assert_equal [saved_avatar.attachment.id, saved_avatar.attachment.id], attachment_ids
    assert_equal 1, ActiveStorage::Blob.where(key: @forced_key).count
    assert_equal 1, ActiveStorage::Attachment.where(record_type: 'User', record_id: @user_id, name: 'avatar').count
  end

  private

  def convert_avatar_concurrently(user_id, forced_key)
    load_ready = Queue.new
    load_start = Queue.new
    attach_ready = Queue.new
    attach_start = Queue.new
    original_attach_avatar_blob = User.instance_method(:attach_avatar_blob)
    results = nil

    # ランダムなkeyを固定し、同時変換によるblobと添付の一意制約違反を決定的に再現する。
    ActiveStorage::Blob.stub(:generate_unique_secure_token, forced_key) do
      User.stub_any_instance(:attach_avatar_blob, coordinated_attach_stub(attach_ready, attach_start, original_attach_avatar_blob)) do
        threads = Array.new(2) { conversion_thread(user_id, load_ready, load_start) }
        barrier_error = synchronize_workers(load_ready, load_start, attach_ready, attach_start)
        results = collect_worker_results(threads)
        worker_error = results.find { |result| result.is_a?(StandardError) }
        raise worker_error if worker_error
        raise barrier_error if barrier_error
      end
    end

    results
  end

  # ワーカーがreadyを通知する前に失敗しても待ち続けないよう、start側を解放してからワーカーの例外を優先する。
  def synchronize_workers(load_ready, load_start, attach_ready, attach_start)
    release_after_two(load_ready, load_start)
    release_after_two(attach_ready, attach_start)
    nil
  rescue StandardError => e
    2.times { load_start << true }
    2.times { attach_start << true }
    e
  end

  def coordinated_attach_stub(ready, start, original_attach_avatar_blob)
    lambda do |custom_blob|
      ready << true
      Timeout.timeout(BARRIER_TIMEOUT) { start.pop }
      original_attach_avatar_blob.bind_call(self, custom_blob)
    end
  end

  def release_after_two(ready, start)
    2.times { pop_with_timeout(ready) }
    2.times { start << true }
  end

  def pop_with_timeout(queue)
    Timeout.timeout(BARRIER_TIMEOUT) { queue.pop }
  end

  # 途中のワーカーの例外で中断せず、全ワーカーの終了を待ってから結果と例外を回収する。
  def collect_worker_results(threads)
    threads.map do |thread|
      thread.value
    rescue StandardError => e
      e
    end
  end

  def create_competing_custom_avatar_blob(user, key)
    ActiveStorage::Blob.create_and_upload!(
      key:,
      io: StringIO.new(processed_avatar_variant(user).download),
      filename: "#{user.login_name}.#{User::AVATAR_FORMAT}",
      content_type: "image/#{User::AVATAR_FORMAT}",
      metadata: { User::CUSTOM_AVATAR_METADATA_KEY => true },
      identify: false
    )
  end

  def processed_avatar_variant(user)
    user.avatar.variant(resize_to_fill: User::AVATAR_SIZE, autorot: true, saver: { strip: true, quality: 60 }, format: User::AVATAR_FORMAT).processed
  end

  def conversion_thread(user_id, ready, start)
    Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        ActiveStorage::Current.url_options = { protocol: 'http', host: 'localhost', port: '3000' }
        user = User.find(user_id)
        original_blob_id = user.avatar.blob.id
        ready << true
        pop_with_timeout(start)

        User.transaction do
          url = user.avatar_url
          sql_result = User.connection.select_value('SELECT 1')
          [url, sql_result, original_blob_id, user.avatar.attachment&.id]
        end
      end
    end
  end

  def cleanup_avatar_storage
    ActiveRecord::Base.connection_pool.with_connection do
      attachments = ActiveStorage::Attachment.where(record_type: 'User', record_id: @user_id, name: 'avatar').includes(:blob).to_a
      blobs = attachments.map(&:blob)
      attachments.each(&:delete)
      blobs << ActiveStorage::Blob.find_by(key: @forced_key)
      blobs << ActiveStorage::Blob.find_by(id: @original_blob_id)
      blobs = blobs.compact.index_by(&:id).values

      cleanup_variant_records(blobs.map(&:id))
      blobs.each do |blob|
        ActiveStorage::Blob.find_by(id: blob.id)&.purge
      end
    end
  end

  def cleanup_variant_records(blob_ids)
    ActiveStorage::VariantRecord.where(blob_id: blob_ids).find_each do |variant_record|
      image_blob = variant_record.image_blob
      variant_record.image_attachment&.delete
      image_blob&.purge
      variant_record.delete
    end
  end
end
