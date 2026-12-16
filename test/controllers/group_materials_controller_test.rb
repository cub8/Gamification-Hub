# frozen_string_literal: true

require 'test_helper'

class GroupMaterialsControllerTest < ActionDispatch::IntegrationTest
  PDF = "%PDF-1.4\n%%EOF\n"

  setup do
    @teacher = FactoryBot.create(:user, :teacher)
    @story_group = FactoryBot.create(:story_group, owner: @teacher)
    @student_user = FactoryBot.create(:user)
    FactoryBot.create(:story_group_student, story_group: @story_group, user: @student_user)
    sign_in @teacher
  end

  def upload(name: 'plan.pdf', content: PDF, type: 'application/pdf')
    Rack::Test::UploadedFile.new(StringIO.new(content), type, original_filename: name)
  end

  def create_material(filename: 'instrukcja.pdf')
    FactoryBot.create(:group_material, group_section: @story_group.default_material_section, filename: filename)
  end

  test 'teacher adds a material to the default section' do
    assert_difference('GroupMaterial.count', 1) do
      post story_group_group_materials_url(@story_group), params: { group_material: { file: upload } }
    end

    material = GroupMaterial.last

    assert_equal 'plan.pdf', material.name
    assert_equal @story_group, material.group_section.story_group
    assert_equal 'Materiały', material.group_section.display_heading
    assert_turbo_redirected_to story_group_url(@story_group)
  end

  test 'adding several materials reuses one section and orders them' do
    2.times do |index|
      post story_group_group_materials_url(@story_group),
           params: { group_material: { file: upload(name: "plik#{index}.pdf") } }
    end

    assert_equal 1, @story_group.group_sections.count
    assert_equal %w[plik1.pdf plik0.pdf], @story_group.group_sections.first.materials.map(&:name)
  end

  test 'a material can be added to a chosen section of the same group' do
    section = FactoryBot.create(:group_section, story_group: @story_group, heading: 'Zadania')

    post story_group_group_materials_url(@story_group),
         params: { group_material: { file: upload, group_section_id: section.id } }

    assert_equal section, GroupMaterial.last.group_section
  end

  test 'a section of another group cannot be targeted' do
    foreign = FactoryBot.create(:group_section)

    assert_no_difference('GroupMaterial.count') do
      post story_group_group_materials_url(@story_group),
           params: { group_material: { file: upload, group_section_id: foreign.id } }
    end

    assert_redirected_to root_url
  end

  test 'a signed blob id sent as the file is ignored' do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(PDF), filename: 'other.pdf',
                                                  content_type: 'application/pdf',)

    assert_no_difference('GroupMaterial.count') do
      post story_group_group_materials_url(@story_group), params: { group_material: { file: blob.signed_id } }
    end

    assert_response :unprocessable_content
  end

  test 'refuses a missing file and an unsupported one' do
    assert_no_difference('GroupMaterial.count') do
      post story_group_group_materials_url(@story_group), params: { group_material: { group_section_id: '' } }

      assert_response :unprocessable_content

      post story_group_group_materials_url(@story_group),
           params: { group_material: { file: upload(name: 'x.html', content: '<html></html>', type: 'text/html') } }

      assert_response :unprocessable_content
    end
  end

  test 'opening the new form does not create a section' do
    assert_no_difference('GroupSection.count') do
      get new_story_group_group_material_url(@story_group)
    end

    assert_response :success
  end

  test 'teacher removes a material' do
    material = create_material

    assert_difference('GroupMaterial.count', -1) do
      delete story_group_group_material_url(@story_group, material)
    end
  end

  test 'confirm_destroy renders' do
    get confirm_destroy_story_group_group_material_url(@story_group, create_material)

    assert_response :success
  end

  test 'a student cannot add or remove materials' do
    material = create_material
    sign_out
    sign_in @student_user

    assert_no_difference('GroupMaterial.count') do
      post story_group_group_materials_url(@story_group), params: { group_material: { file: upload } }
      delete story_group_group_material_url(@story_group, material)
    end

    assert_redirected_to root_url
  end

  test 'a teacher of another group cannot manage this one' do
    material = create_material
    sign_out
    sign_in FactoryBot.create(:user, :teacher)

    delete story_group_group_material_url(@story_group, material)

    assert_predicate GroupMaterial.where(id: material.id), :exists?
  end

  test 'destroying returns to the page the teacher came from' do
    delete story_group_group_material_url(@story_group, create_material)

    assert_turbo_redirected_to story_group_url(@story_group)

    delete story_group_group_material_url(@story_group, create_material, return_to: 'index')

    assert_turbo_redirected_to story_group_group_materials_url(@story_group)
  end

  test 'adding from the materials page returns there' do
    post story_group_group_materials_url(@story_group), params: { return_to: 'index', group_material: { file: upload } }

    assert_turbo_redirected_to story_group_group_materials_url(@story_group)
  end

  test 'an unknown return_to falls back to the group page' do
    post story_group_group_materials_url(@story_group),
         params: { return_to: 'https://evil.example', group_material: { file: upload } }

    assert_turbo_redirected_to story_group_url(@story_group)
  end

  test 'group page lists only the three newest materials and links to the rest' do
    %w[a.pdf b.pdf c.pdf d.pdf].each { |name| create_material(filename: name) }

    get story_group_url(@story_group)

    assert_select '.gh-materials-panel .gh-material-link', count: 3
    assert_select '.gh-materials-panel .gh-material-link', text: 'd.pdf'
    assert_select '.gh-materials-panel .gh-material-link', text: 'a.pdf', count: 0
    assert_select '.gh-materials-panel a[href=?]', story_group_group_materials_path(@story_group),
                  text: /Wszystkie materiały \(4\)/
  end

  test 'group page has no link to the full list when everything fits' do
    create_material

    get story_group_url(@story_group)

    assert_select '.gh-materials-panel a[href=?]', story_group_group_materials_path(@story_group), count: 0
  end

  test 'group page offers an empty panel to the teacher when nothing was added yet' do
    get story_group_url(@story_group)

    assert_select '.gh-materials-panel h2', text: 'Materiały'
    assert_select '.gh-materials-panel .gh-explainer-note'
    assert_select '.gh-materials-panel a', text: /Dodaj plik/
    assert_equal 0, GroupSection.count
  end

  test 'group page shows a student the materials without management controls' do
    material = create_material(filename: 'instrukcja.pdf')
    sign_out
    sign_in @student_user

    get story_group_url(@story_group)

    assert_select '.gh-materials-panel .gh-material-link[href=?]',
                  story_group_group_material_download_path(@story_group, material)
    assert_select '.gh-materials-panel a', text: /Dodaj plik/, count: 0
    assert_select '.gh-materials-panel a[href*="confirm_destroy"]', count: 0
  end

  test 'group page shows a student nothing when there are no materials' do
    sign_out
    sign_in @student_user

    get story_group_url(@story_group)

    assert_response :success
    assert_select '.gh-materials-panel', count: 0
  end

  test 'materials page lists every material, newest first, with controls for the teacher' do
    %w[a.pdf b.pdf c.pdf d.pdf].each { |name| create_material(filename: name) }

    get story_group_group_materials_url(@story_group)

    assert_select '.gh-material-link', text: /\.pdf/, count: 4
    assert_equal %w[d.pdf c.pdf b.pdf a.pdf], css_select('.gh-material-link').map(&:text)
    assert_select 'a[href*="confirm_destroy"]', count: 4
    assert_select 'a', text: /Dodaj plik/
  end

  test 'materials page shows the teacher an empty section to start from' do
    get story_group_group_materials_url(@story_group)

    assert_response :success
    assert_select '.gh-materials-panel a', text: /Dodaj plik/
    assert_equal 0, GroupSection.count
  end

  test 'materials page shows a student the files without controls, or an empty state' do
    sign_out
    sign_in @student_user

    get story_group_group_materials_url(@story_group)

    assert_select '.gh-empty-state'

    create_material
    get story_group_group_materials_url(@story_group)

    assert_select '.gh-material-link', count: 1
    assert_select 'a', text: /Dodaj plik/, count: 0
    assert_select 'a[href*="confirm_destroy"]', count: 0
  end

  test 'materials page is closed to outsiders' do
    sign_out
    sign_in FactoryBot.create(:user)

    get story_group_group_materials_url(@story_group)

    assert_redirected_to root_url
  end

  test 'the group navigation links to the materials page' do
    get story_group_group_materials_url(@story_group)

    assert_select 'a[href=?]', story_group_group_materials_path(@story_group), text: /Materiały/
  end
end
