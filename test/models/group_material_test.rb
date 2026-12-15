# frozen_string_literal: true

require 'test_helper'

class GroupMaterialTest < ActiveSupport::TestCase
  PDF = "%PDF-1.4\n%%EOF\n"
  ZIP = "PK\x03\x04#{"\x00" * 40}".freeze

  setup do
    @section = FactoryBot.create(:group_section)
  end

  def build_material(filename: 'plan.pdf', content: PDF)
    material = @section.materials.new
    material.file.attach(io: StringIO.new(content), filename: filename)
    material
  end

  test 'is valid with a pdf and is named after the file' do
    material = build_material(filename: 'Instrukcja do labów.pdf')

    assert_predicate material, :valid?
    assert_equal 'Instrukcja do labów.pdf', material.name
  end

  test 'is invalid without a file' do
    material = @section.materials.new

    assert_not material.valid?
    assert_predicate material.errors[:file], :any?
  end

  test 'rejects a file over the size limit' do
    material = build_material(content: ('a' * GroupMaterial::MAX_FILE_SIZE) + PDF)

    assert_not material.valid?
    assert_predicate material.errors[:file], :any?
  end

  test 'rejects html and executables' do
    {
      'page.html' => '<html><script>alert(1)</script></html>',
      'run.exe'   => "MZ\x90\x00#{"\x00" * 60}",
    }.each do |name, content|
      assert_not build_material(filename: name, content: content).valid?, "#{name} should be rejected"
    end
  end

  test 'rejects an allowed type behind a wrong extension' do
    assert_not build_material(filename: 'plan.exe').valid?
  end

  test 'rejects a script disguised as a pdf by name' do
    assert_not build_material(content: '<html><script>1</script></html>').valid?
  end

  test 'accepts text, csv and archives' do
    { 'a.txt' => "hello\n", 'a.csv' => "a,b\n1,2\n", 'a.zip' => ZIP }.each do |name, content|
      assert_predicate build_material(filename: name, content: content), :valid?, "#{name} should be accepted"
    end
  end

  test 'icon follows the extension' do
    assert_equal 'fa-file-pdf', build_material.icon
    assert_equal 'fa-file-zipper', build_material(filename: 'a.zip', content: ZIP).icon
  end

  test 'newest_first puts the latest upload on top' do
    older = FactoryBot.create(:group_material, group_section: @section)
    newer = FactoryBot.create(:group_material, group_section: @section)

    assert_equal [newer, older], @section.materials.to_a
  end

  test 'deleting a section removes its materials' do
    FactoryBot.create(:group_material, group_section: @section)

    assert_difference('GroupMaterial.count', -1) { @section.destroy }
  end

  test 'deleting a group removes its sections and materials' do
    FactoryBot.create(:group_material, group_section: @section)

    assert_difference(['GroupSection.count', 'GroupMaterial.count'], -1) { @section.story_group.destroy }
  end
end
