# frozen_string_literal: true

require 'test_helper'

# 別々の接続で並行して初回登録したときに、User#webauthn_id! が
# 先に保存した値を上書きしないことを確かめる。
# ワーカースレッドが互いのコミットと行ロックを見られるよう、トランザクションを使わない。
class UserWebauthnIdConcurrencyTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    @user_id = users(:kimura).id
  end

  teardown do
    User.where(id: @user_id).update_all(webauthn_id: nil) # rubocop:disable Rails/SkipsModelValidations
  end

  test '#webauthn_id! returns the same user handle for concurrent first registrations' do
    gate = Queue.new
    threads = Array.new(4) do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          user = User.find(@user_id)
          gate.pop
          user.webauthn_id!
        end
      end
    end
    sleep 0.1
    threads.size.times { gate << true }

    handles = threads.map(&:value)

    assert_equal 1, handles.uniq.size
    # テストはクエリキャッシュの中で動くため、他の接続が保存した値をキャッシュを通さずに読む。
    assert_equal(handles.first, User.uncached { User.find(@user_id).webauthn_id })
  end
end
