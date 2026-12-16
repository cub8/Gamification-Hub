# frozen_string_literal: true

require 'test_helper'

class ItemsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @teacher = FactoryBot.create(:user, role: :teacher)
    @story_group = FactoryBot.create(:story_group, owner: @teacher)
    sign_in @teacher
  end

  test 'should get new_import' do
    get new_import_story_group_items_url(@story_group)
    assert_response :success
  end

  test 'import shows a preview of the parsed file without persisting anything' do
    assert_no_difference('Item.count') do
      post import_story_group_items_url(@story_group),
           params: { file: fixture_file_upload('items_import.csv', 'text/csv') }
    end

    assert_response :success
    assert_select 'input[name="setup[items][0][name]"][value="Konsultacja"]'
  end

  test 'import preview carries the purchase limit from the file, and confirm saves it' do
    csv = "nazwa,opis_dydaktyczny,cena,limit_zakupów\nTarcza,Opis,15,2\nZegar,Opis,10,abc\n"
    file = Rack::Test::UploadedFile.new(StringIO.new(csv), 'text/csv', original_filename: 'items.csv')

    assert_no_difference('Item.count') { post import_story_group_items_url(@story_group), params: { file: file } }

    assert_response :success
    assert_select 'input[name="setup[items][0][purchase_limit]"][value="2"]'
    assert_select 'input[name="setup[items][1][purchase_limit]"]:not([value])'
    assert_select '.gh-field-error', text: /Zegar/

    assert_difference('Item.count', 1) { confirm_import_with(purchase_limit: '2') }

    assert_equal 2, Item.find_by!(name: 'Tarcza').purchase_limit
  end

  test 'confirm_import ignores a tampered limit instead of failing' do
    assert_difference('Item.count', 1) { confirm_import_with(purchase_limit: '99999999999999') }

    assert_nil Item.find_by!(name: 'Tarcza').purchase_limit
  end

  test 'saving the form with an absurd limit shows an error instead of failing' do
    item = {
      name:                 'X',
      didactic_description: 'Opis',
      price:                '10',
      icon_glyph:           'shield',
      purchase_limit:       '99999999999999',
    }

    post story_group_items_url(@story_group), params: { item: item }

    assert_response :unprocessable_content
  end

  test 'import of a file exported before the limit column existed shows the preview' do
    csv = "nazwa,opis_dydaktyczny,cena\nTarcza,Opis,15\n"
    file = Rack::Test::UploadedFile.new(StringIO.new(csv), 'text/csv', original_filename: 'items.csv')

    assert_no_difference('Item.count') { post import_story_group_items_url(@story_group), params: { file: file } }

    assert_response :success
    assert_select '.gh-field-error', count: 0
    assert_select 'input[type=hidden][value=Tarcza]'
  end

  test 'the teacher list shows the purchase limit of an item and only of that item' do
    FactoryBot.create(:item, story_group: @story_group, name: 'Z limitem', purchase_limit: 3)
    FactoryBot.create(:item, story_group: @story_group, name: 'Bez limitu', purchase_limit: nil)

    get story_group_items_url(@story_group)

    assert_response :success
    assert_select '.gh-tag--limit', count: 1, text: /Limit: 3/
  end

  test 'import shows an inline error for an unparseable file instead of redirecting' do
    assert_no_difference('Item.count') do
      post import_story_group_items_url(@story_group),
           params: { file: fixture_file_upload('malformed_import.csv', 'text/csv') }
    end

    assert_response :unprocessable_content
    assert_select '.gh-field-error', text: /nie udało się odczytać/i
  end

  test 'confirm_import persists the previewed item, resolving an existing rank reference' do
    rank = FactoryBot.create(:rank, story_group: @story_group)

    assert_difference('Item.count', 1) do
      post confirm_import_story_group_items_url(@story_group),
           params: {
             setup: {
               items: {
                 '0' => {
                   name:                 'Konsultacja',
                   price:                '15',
                   didactic_description: 'Opis',
                   icon_glyph:           'chat',
                   can_buy_at_0_lives:   '0',
                   unlock_rank:          "existing:#{rank.id}",
                 },
               },
             },
           }
    end

    assert_turbo_redirected_to story_group_items_url(@story_group)
    assert_equal rank, Item.last.unlock_rank
  end

  private

  def confirm_import_with(**overrides)
    row = {
      name:                 'Tarcza',
      price:                '15',
      didactic_description: 'Opis',
      icon_glyph:           'chat',
      can_buy_at_0_lives:   '0',
    }.merge(overrides)

    post confirm_import_story_group_items_url(@story_group), params: { setup: { items: { '0' => row } } }
  end
end
