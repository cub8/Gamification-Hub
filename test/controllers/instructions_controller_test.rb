# frozen_string_literal: true

require 'test_helper'

class InstructionsControllerTest < ActionDispatch::IntegrationTest
  test 'guests can read every guide without signing in' do
    InstructionGuide::KEYS.each do |key|
      get instruction_path(key)

      assert_response :success, key
      assert_select '.gh-auth-card--wide .gh-guide-section'
    end
  end

  test 'guests are sent to the sign-in guide and see its tab' do
    get instructions_path

    assert_redirected_to instruction_path('login')

    follow_redirect!
    assert_select '.gh-group-tab', text: 'Logowanie'
  end

  test 'the login screen links to the guides instead of a contact' do
    get login_path

    assert_select '.gh-auth-footer a[href=?]', instructions_path
  end

  test 'students are sent to the student guide' do
    sign_in create(:user, :student)

    get instructions_path

    assert_redirected_to instruction_path('student')
  end

  test 'teachers and admins are sent to the teacher guide' do
    sign_in create(:user, :organization_admin)

    get instructions_path

    assert_redirected_to instruction_path('teacher')
  end

  test 'signed-in users get the guides inside the app, without the sign-in tab' do
    sign_in create(:user, :teacher)

    get instruction_path('teacher')

    assert_response :success
    assert_select '.gh-app-shell .gh-guide'
    assert_select '.gh-group-tab', text: 'Logowanie', count: 0
    assert_select '.gh-group-tab[aria-current=true]', text: 'Dla nauczyciela'
  end

  test 'videos are embedded and load only when opened' do
    get instruction_path('teacher')

    assert_select '.gh-guide-video[data-guide-video-src-value*=?]', 'youtube-nocookie.com/embed/c0vrqqZCk0c'
    assert_select '.gh-guide-video iframe[src]', count: 0
  end

  test 'the account menu links to the guides' do
    sign_in create(:user, :student)

    get home_path

    assert_select '#gh-account-menu a[href=?]', instructions_path
  end

  test 'an unknown guide is not found' do
    get instruction_path('nope')

    assert_redirected_to root_path
  end

  test 'new users see the banner leading to their guide' do
    sign_in create(:user, :student)

    get home_path

    assert_select '#instructions-banner a[href=?]', instruction_path('student')
  end

  test 'closing the banner hides it for good' do
    user = create(:user, :teacher)
    sign_in user

    delete dismiss_instructions_path, as: :turbo_stream

    assert_response :success
    assert_match 'turbo-stream action="remove" target="instructions-banner"', response.body
    assert user.reload.instructions_hidden?

    get home_path
    assert_select '#instructions-banner', count: 0
  end

  test 'closing the banner needs an account' do
    delete dismiss_instructions_path

    assert_redirected_to login_path
  end
end
