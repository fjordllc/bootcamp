# frozen_string_literal: true

require 'application_system_test_case'
require 'supports/registration_invitation_helper'

module SignUp
  class TraineeTest < ApplicationSystemTestCase
    include RegistrationInvitationHelper

    setup do
      @delivery_mode = AbstractNotifier.delivery_mode
      AbstractNotifier.delivery_mode = :normal
      @bot_token = Discord::Server.authorize_token
      Discord::Server.authorize_token = nil
      Capybara.reset_sessions!
    rescue Net::ReadTimeout
      # セッションリセット時のタイムアウトは無視して続行
    end

    teardown do
      AbstractNotifier.delivery_mode = @delivery_mode
      Discord::Server.authorize_token = @bot_token
    end

    test 'sign up as a trainee who pays by invoice' do
      visit_registration_invitation 'trainee_invoice_payment'

      email = 'natsumi@example.com'

      within 'form[name=user]' do
        fill_in 'user[login_name]', with: 'foo'
        fill_in 'user[email]', with: email
        fill_in 'user[name]', with: 'テスト 夏美'
        fill_in 'user[name_kana]', with: 'テスト ナツミ'
        fill_in 'user[description]', with: 'テスト夏美です。'
        fill_in 'user[password]', with: 'testtest'
        fill_in 'user[password_confirmation]', with: 'testtest'
        select '学生', from: 'user[job]'
        find('label', text: 'Mac（Intel チップ）').click
        check 'Rubyの経験あり', allow_label_click: true
        first('.choices__inner').click
        find('.choices__item--choice', text: 'Fjord inc.').click
        find('label', text: 'アンチハラスメントポリシーに同意').click
        find('label', text: '利用規約に同意').click
      end

      click_button '参加する'
      assert_text '研修生登録が完了しました'
      assert User.find_by(email:).trainee?
      assert_user_has_notification(user: users(:komagata), kind: Notification.kinds[:signed_up], text: 'fooさん(研修生)が新しく入会しました！')
    end

    test 'sign up as a trainee who pays by credit card' do
      visit_registration_invitation 'trainee_credit_card_payment'

      email = 'natsumi@example.com'

      within 'form[name=user]' do
        fill_in 'user[login_name]', with: 'foo'
        fill_in 'user[email]', with: email
        fill_in 'user[name]', with: 'テスト 夏美'
        fill_in 'user[name_kana]', with: 'テスト ナツミ'
        fill_in 'user[description]', with: 'テスト夏美です。'
        fill_in 'user[password]', with: 'testtest'
        fill_in 'user[password_confirmation]', with: 'testtest'
        select '学生', from: 'user[job]'
        find('label', text: 'Mac（Intel チップ）').click
        check 'Rubyの経験あり', allow_label_click: true
        first('.choices__inner').click
        find('.choices__item--choice', text: 'Fjord inc.').click
        find('label', text: 'アンチハラスメントポリシーに同意').click
        find('label', text: '利用規約に同意').click
      end

      fill_stripe_element('4242 4242 4242 4242', '12 / 50', '111')

      VCR.use_cassette 'sign_up/valid-card', record: :once, match_requests_on: %i[method uri] do
        click_button '参加する'
        assert_text '研修生登録が完了しました'
      end
      assert User.find_by(email:).trainee?
    end

    test 'sign up as a trainee who selects invoice for payment' do
      visit_registration_invitation 'trainee_select_a_payment_method'

      email = 'natsumi@example.com'

      within 'form[name=user]' do
        fill_in 'user[login_name]', with: 'foo'
        fill_in 'user[email]', with: email
        fill_in 'user[name]', with: 'テスト 夏美'
        fill_in 'user[name_kana]', with: 'テスト ナツミ'
        fill_in 'user[description]', with: 'テスト夏美です。'
        fill_in 'user[password]', with: 'testtest'
        fill_in 'user[password_confirmation]', with: 'testtest'
        select '学生', from: 'user[job]'
        find('label', text: 'Mac（Intel チップ）').click
        check 'Rubyの経験あり', allow_label_click: true
        find('label', text: '請求書払い').click
        first('.choices__inner').click
        find('.choices__item--choice', text: 'Fjord inc.').click
        find('label', text: 'アンチハラスメントポリシーに同意').click
        find('label', text: '利用規約に同意').click
      end

      click_button '参加する'
      assert_text '研修生登録が完了しました'
      assert User.find_by(email:).trainee?
    end

    test 'sign up as a trainee by invoice after card payment is blocked without Stripe.js' do
      email = 'natsumi@example.com'

      without_stripe_js do
        visit_registration_invitation 'trainee_select_a_payment_method'

        within 'form[name=user]' do
          fill_in 'user[login_name]', with: 'foo'
          fill_in 'user[email]', with: email
          fill_in 'user[name]', with: 'テスト 夏美'
          fill_in 'user[name_kana]', with: 'テスト ナツミ'
          fill_in 'user[description]', with: 'テスト夏美です。'
          fill_in 'user[password]', with: 'testtest'
          fill_in 'user[password_confirmation]', with: 'testtest'
          select '学生', from: 'user[job]'
          find('label', text: 'Mac（Intel チップ）').click
          check 'Rubyの経験あり', allow_label_click: true
          find('label', text: 'クレジットカード払い').click
          first('.choices__inner').click
          find('.choices__item--choice', text: 'Fjord inc.').click
          find('label', text: 'アンチハラスメントポリシーに同意').click
          find('label', text: '利用規約に同意').click
        end
        assert_text 'クレジットカードの入力欄を読み込めませんでした。'

        click_button '参加する'
        assert_current_path new_user_path, ignore_query: true
        assert_nil User.find_by(email:)

        find('label', text: '請求書払い').click
        click_button '参加する'
        assert_text '研修生登録が完了しました'
      end
      assert User.find_by(email:).trainee?
    end

    test 'sign up as a trainee who selects a credit card for payment' do
      visit_registration_invitation 'trainee_select_a_payment_method'

      email = 'natsumi@example.com'

      within 'form[name=user]' do
        fill_in 'user[login_name]', with: 'foo'
        fill_in 'user[email]', with: email
        fill_in 'user[name]', with: 'テスト 夏美'
        fill_in 'user[name_kana]', with: 'テスト ナツミ'
        fill_in 'user[description]', with: 'テスト夏美です。'
        fill_in 'user[password]', with: 'testtest'
        fill_in 'user[password_confirmation]', with: 'testtest'
        select '学生', from: 'user[job]'
        find('label', text: 'Mac（Intel チップ）').click
        check 'Rubyの経験あり', allow_label_click: true
        first('.choices__inner').click
        find('.choices__item--choice', text: 'Fjord inc.').click
        find('label', text: 'アンチハラスメントポリシーに同意').click
        find('label', text: '利用規約に同意').click
      end

      page.execute_script(<<~JS)
        const creditCardCheckBox = document.querySelector('.selectable-credit-card-box')
        if (!creditCardCheckBox.checked) {
          creditCardCheckBox.click()
        }
      JS
      assert_no_selector '#card.hidden'
      page.execute_script(<<~JS)
        const hiddenInput = document.createElement('input')
        hiddenInput.setAttribute('type', 'hidden')
        hiddenInput.setAttribute('name', 'stripeToken')
        hiddenInput.setAttribute('value', 'tok_visa')
        document.getElementById('payment-form').appendChild(hiddenInput)
      JS

      VCR.use_cassette 'sign_up/valid-card', record: :once, match_requests_on: %i[method uri] do
        page.execute_script("document.getElementById('payment-form').submit()")
        assert_text '研修生登録が完了しました'
      end
      assert User.find_by(email:).trainee?
    end

    test 'sign up as a trainee with company_id and course_id' do
      course = courses(:course1)
      company = companies(:company4)
      visit_registration_invitation 'trainee_invoice_payment', company_id: company.id, course_id: course.id

      email = 'fuyuko@example.com'

      within 'form[name=user]' do
        fill_in 'user[login_name]', with: 'foo'
        fill_in 'user[email]', with: email
        fill_in 'user[name]', with: 'テスト ふゆこ'
        fill_in 'user[name_kana]', with: 'テスト フユコ'
        fill_in 'user[description]', with: 'テストふゆこです。'
        fill_in 'user[password]', with: 'testtest'
        fill_in 'user[password_confirmation]', with: 'testtest'
        select '学生', from: 'user[job]'
        find('label', text: 'Mac（Intel チップ）').click
        check 'Rubyの経験あり', allow_label_click: true
        find('label', text: 'アンチハラスメントポリシーに同意').click
        find('label', text: '利用規約に同意').click
      end

      click_button '参加する'
      assert_text 'メールからサインアップを完了させてください。'
      user = User.find_by(email:)
      assert_equal user.course_id, course.id
      assert_equal user.company_id, company.id
    end

    test 'job seeker option is hidden for trainee invoice payment' do
      assert_job_seeker_option_hidden_for('trainee_invoice_payment')
    end

    test 'job seeker option is hidden for trainee credit card payment' do
      assert_job_seeker_option_hidden_for('trainee_credit_card_payment')
    end

    test 'job seeker option is hidden for trainee select a payment method' do
      assert_job_seeker_option_hidden_for('trainee_select_a_payment_method')
    end

    private

    def assert_job_seeker_option_hidden_for(role)
      Capybara.using_driver(:rack_test) do
        visit_registration_invitation role
        assert_selector 'form[name=user]'
        assert_no_selector "input[name='user[job_seeker]']", visible: :all
      end
    end
  end
end
