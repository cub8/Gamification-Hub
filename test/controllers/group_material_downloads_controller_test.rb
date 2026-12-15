# frozen_string_literal: true

require 'test_helper'

class GroupMaterialDownloadsControllerTest < ActionDispatch::IntegrationTest
  PDF = "%PDF-1.4\n%%EOF\n"

  setup do
    @teacher = FactoryBot.create(:user, :teacher)
    @story_group = FactoryBot.create(:story_group, owner: @teacher)
    @student_user = FactoryBot.create(:user)
    FactoryBot.create(:story_group_student, story_group: @story_group, user: @student_user)
    @material = FactoryBot.create(:group_material, group_section: @story_group.default_material_section)
  end

  def download(group = @story_group)
    get story_group_group_material_download_url(group, @material)
  end

  test 'the teacher downloads a material as an attachment' do
    sign_in @teacher
    download

    assert_response :success
    assert_equal PDF, response.body
    assert_match(/\Aattachment; filename="instruction\.pdf"/, response.headers['Content-Disposition'])
  end

  test 'a student downloads a material' do
    sign_in @student_user
    download

    assert_response :success
    assert_equal PDF, response.body
  end

  test 'someone outside the group cannot download' do
    sign_in FactoryBot.create(:user)
    download

    assert_redirected_to root_url
  end

  test 'a material is not reachable through another group' do
    sign_in @teacher
    download(FactoryBot.create(:story_group, owner: @teacher))

    assert_redirected_to root_url
  end

  test 'anonymous visitors cannot download' do
    download

    assert_response :redirect
    assert_no_match(/%PDF/, response.body)
  end

  test 'a stored file that vanished from the disk answers not found instead of failing' do
    sign_in @teacher
    @material.file.blob.service.delete(@material.file.blob.key)
    download

    assert_response :not_found
  end

  test 'the content type is never an executable page' do
    sign_in @teacher
    download

    assert_not_includes response.headers['Content-Type'], 'html'
    assert_equal 'nosniff', response.headers['X-Content-Type-Options']
  end
end
