# frozen_string_literal: true

require 'test_helper'

class WebauthnChallengeTest < ActiveSupport::TestCase
  test '.consume succeeds only once' do
    WebauthnChallenge.issue!('challenge-1', purpose: 'authentication')

    assert WebauthnChallenge.consume('challenge-1', purpose: 'authentication')
    assert_not WebauthnChallenge.consume('challenge-1', purpose: 'authentication')
  end

  test '.consume rejects challenge for other purpose or user' do
    user = users(:kimura)
    WebauthnChallenge.issue!('challenge-1', purpose: 'registration', user:)

    assert_not WebauthnChallenge.consume('challenge-1', purpose: 'authentication')
    assert_not WebauthnChallenge.consume('challenge-1', purpose: 'registration', user: users(:hajime))
    assert WebauthnChallenge.consume('challenge-1', purpose: 'registration', user:)
  end

  test '.consume rejects expired challenge' do
    WebauthnChallenge.issue!('challenge-1', purpose: 'authentication')

    travel WebauthnChallenge::TTL + 1.second do
      assert_not WebauthnChallenge.consume('challenge-1', purpose: 'authentication')
    end
  end

  test '.consume rejects blank challenge' do
    assert_not WebauthnChallenge.consume(nil, purpose: 'authentication')
  end

  test '.issue! deletes expired challenges' do
    WebauthnChallenge.issue!('old-challenge', purpose: 'authentication')

    travel WebauthnChallenge::TTL + 1.second do
      WebauthnChallenge.issue!('new-challenge', purpose: 'authentication')
    end

    assert_equal %w[new-challenge], WebauthnChallenge.pluck(:challenge)
  end
end
