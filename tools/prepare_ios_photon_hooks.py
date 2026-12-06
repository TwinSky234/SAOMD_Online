"""Prepare the signed iOS startup/observation/Photon sites locally.

Creates new working files only. No IPA is generated and no account, save,
emulator or phone is accessed. Original section addresses/data are preserved
except for the explicitly selected ARM64 branch instructions.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import lief
from normalize_ios_graft import normalize

SHA='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
HOOKS={'tutorial_profile_reset':0x3fda10,'tutorial_potion_popup_submit':0x23b720,'original_section_resource_update':0x6b98b8,'castle_invite_open':0xf0c10,'castle_invite_guild_event':0xf012c,'guild_upgrade_material_guard':0x3ff644,'social_transport':0x23da78,'event_notice_dispatch':0xd2d8,'pvp_rewards_button':0x2c5a68,'pvp_matching':0x1e0a94,'pvp_poll':0x1e0a98,'pvp_cancel':0x1e0a9c,
    'pvp_npc_profile':0x1e0aa0,'pvp_available':0x1e0aa4,'pvp_select_period_panel':0xadac8,'pvp_battle_save_observer':0x40e5a4,
    'pvp_lobby_crowns':0x6d88c8,'pvp_result_crowns':0xe00d8,
    'pvp_result_exp_finish':0x2bc900,'pvp_result_exp_show':0x2bcc48,'pvp_battle_skill_rows':0x1a03f0,
    'equipment_evolution_tap':0x3ea51c,'equipment_evolution_confirmation':0x3ea92c,'equipment_evolution_request_builder':0x4080c0,
    'original_diamond_shop_restore':0x4eaba4,'original_diamond_shop_purchase':0x41452c,'quest_battle_drop_factory':0x3a92a8,
    'owned_skill_slot':0x1dcf1c,'owned_exp_potion':0x1dd770,'owned_ability_bulk':0x1e0ca8,'owned_ability_fetch':0x1dcb74,'owned_ability_update':0x1dcf0c,'owned_equipment_sell_driver':0x1d8e78,'owned_equipment_strengthen_driver':0x1d8e7c,'owned_equipment_evolve_driver':0x1d92c0,'original_rank_quest_start':0x3ff2b8,'owned_quest_rank_result':0x1d5630,'chapter_tutorial_selection_observer':0x50ffe8,'chapter_tutorial_click_observer':0x50ffb4,
    'owned_treasure_fetch':0x1dc7fc,'owned_treasure_open':0x1dca5c,'story_archive_chapter_append':0xa29da8,
    'original_download_layer_enter':0x8644c,'original_download_layer_exit':0x86c20,
    'server_entry_on_title_startup':0x411ebc,'server_resource_after_title_movie':0x14a7a0,'server_resource_after_policy':0x14c7c8,
    'server_resource_repair_confirm':0x4bd1e4,'server_resource_repair_update':0x4e2af4,'seasonal_town_background':0x1efe70,
    'scout_details_button':0x20fbb0,'scout_record_crystal_button':0x20fae4,'scout_layout':0x20b480,'scout_record_crystal_selection':0x1e0ab8,'scout_featured_trial':0x184fb4,'costume_save_result':0x4460a8,
    'main_story_quest_number_presentation':0x2d8150,'extra_quest_featured_ranking':0x30d994,'event_ranking_fetch':0x1dee0c,'event_ranking_rewards':0x4100dc,'event_ranking_loaded':0x62d8e8,'event_ranking_score_widget':0x49475c,
    'event_ranking_score_show':0x496bec,'event_ranking_podium_palette':0x51dff0,
    'event_ranking_row_texture':0xa64d78,'event_ranking_badge_texture':0xb3f3f0,'event_point_rewards':0xf4040,
    'chapter_difficulty_presentation':0x163c8c,
    'quest_save_observer':0x3ff82c,'quest_save_ack':0x424bcc,'quest_result_match':0x424d9c,
    'story_completion_observer':0x4133f0,'story_world_projection':0x421660,'story_level_projection':0x4242f4,
    'story_world_tabs':0x50d054,'story_world_unlock_direction':0x566ff4,'story_unlock_direction_saved':0x6fa04c,'story_archive_entries':0x115570,
    'event_story_archive_init':0x115f9c,
    'quest_board_scheduled_events':0x412e74,
    'original_coop_create_name_route':0x38499c,
    'owned_footer_touch':0xfb334,'public_notices_action':0x70a568,
    'original_item_exchange_list':0x1dfeb0,'original_item_exchange_submit':0x1dfebc,
    'original_event_ep_market_balance':0x104c54,
    'owned_town_shop_widget':0x61377c,'owned_footer_ui_init':0xf8d08,'owned_footer_layer_enter':0x4fbdb0,
    'owned_party_read':0x1d8200,'owned_inventory_read':0x4032c8,'menu_scene_availability_observer':0x690dc0,
    'owned_party_edit':0x1d854c,'owned_party_growth_ui':0x175b68,'owned_party_attribute_button':0x748890,
    'shadowy_castle_floor_reward_button':0x2ea3e8,
    'owned_ability_bulk_preview':0x5d4e8,
    'current_party_acknowledgement':0x1dcb20,'owned_feature_presence':0x4fd7ac,
    'town_scout_target_route':0x4383a4,'town_promo_driver':0x1df8f8,'scout_catalog_driver':0x1dea4c,'scout_draw_driver':0x1dea54,'mission_list_driver':0x1df4dc,
    'gift_list_driver':0x1dd07c,'mission_claim_driver':0x1df4e0,
    'mission_claim_all_driver':0x1df4e4,'gift_claim_driver':0x1dcb54,
    'persistent_resource_filename':0xa05e24,'medal_scout_scale9_file_texture':0xab6b68,
    'startup_observer':0x32a320,'town_observer':0x140858,
    'town_interaction_frame':0x1409e4,'town_daily_bonus':0x140cf4,'town_chat_touch_toggle':0xfd734,'town_send_comment':0x40f15c,
    'owned_status_edit_button':0x71384c,'owned_status_editor_profile_lookup':0x712714,
    'owned_status_title_name':0x713030,'owned_title_picker_name':0x464e08,
    'owned_profile_display_title_set':0x407abc,'owned_profile_display_title_remove':0x407d00,
    'original_startup_scene_transition':0x228ae8,'original_intro_update_observer':0x721558,
    'startup_registration_driver':0x1d6490,'startup_profile_driver':0x1d6780,
    'startup_name_driver':0x1d7274,
    'startup_tutorial_snapshot_driver':0x1d6cf8,'startup_tutorial_progress_driver':0x1df264,
    'startup_tutorial_start_driver':0x1df4a8,'startup_tutorial_clear_driver':0x1df4c8,
    'profile_loaded_before_scene':0x3fe04c,'device_transfer_menu_event':0xd3f8,
    'transfer_password_enter':0x6bd48,'transfer_password_submit':0x6b8c4,
    'transfer_input_submit':0x10ad18,'transfer_confirm_enter':0x6f7784,'transfer_confirm_submit':0x6f780c,
    'coop_peer_profile_driver':0x1d92cc,
    'scoped_network_connect_offline_read':0x665198,
    'party_ready_player_property':0x38b17c,
    'coop_departure_update_driver':0x1dcb5c,
    'coop_create_driver':0x1dcb58,'coop_join_driver':0x1dcb6c,
    'coop_search_driver':0x1dcb68,
    'native_outgoing_packet_array':0x10d538,
    'native_incoming_message_constructor':0x1b177c,'native_incoming_message_destructor':0x1b178c,
    'original_network_frame_observer':0x10d0f0,
    'network_constructor_scope':0x10c6e8,'sdk_client_constructor':0x790650,
    'sdk_connect':0x790dac,'sdk_select_region':0x7925d8,
    'native_connect_callback':0x10dab0,'native_disconnect_callback':0x10db98,
    'sdk_common_destructor':0x790a34,'party_room_properties':0x38545c,
    'sdk_room_property_publish':0x79ad3c,'party_actor_id_lookup':0x10d8c8,
}


def prepare(binary,grafter,output):
    raw=binary.read_bytes()
    if hashlib.sha256(raw).hexdigest()!=SHA:raise ValueError('Wrong original build609 ARM64 image')
    output.mkdir(parents=True,exist_ok=False)
    original=lief.MachO.parse(str(binary)).at(0)
    sections={(s.segment_name,s.name):(s.virtual_address,bytes(s.content)) for s in original.sections}
    original.remove_signature()
    original.add_library('@executable_path/Frameworks/SaomdBridge.dylib')
    working=output/'QAGL-grafted-windows24'
    original.write(str(working))
    before=lief.MachO.parse(str(working)).at(0)
    for section in before.sections:
        key=(section.segment_name,section.name)
        if key in sections:assert (section.virtual_address,bytes(section.content))==sections[key],key
    offsets=sorted(HOOKS.values())
    subprocess.run([str(grafter.resolve()),str(working.resolve()),*map(hex,offsets)],check=True)
    fixed,reports=normalize(working.read_bytes(),offsets)
    target=output/'QAGL-photon-hooks-darwin20'
    target.write_bytes(fixed)
    result=lief.MachO.parse(str(target)).at(0)
    assert not result.has_code_signature
    text_segments=[s for s in result.segments if s.name.startswith('__FRIDA_TEXT')]
    assert text_segments
    def content(address,size):
        if not size:return b''
        return bytes(result.get_content_from_virtual_address(address,size))
    branches=[]
    for offset in offsets:
        address=result.imagebase+offset
        instruction=struct.unpack('<I',content(address,4))[0]
        assert instruction&0xfc000000==0x14000000,hex(offset)
        delta=instruction&0x3ffffff
        if delta&0x2000000:delta-=0x4000000
        destination=address+delta*4
        assert any(s.virtual_address<=destination<s.virtual_address+s.virtual_size for s in text_segments)
        branches.append(dict(offset=hex(offset),target=hex(destination)))
    # Full original section comparison, masking ONLY the selected hook words.
    for key,(address,expected) in sections.items():
        actual=bytearray(content(address,len(expected)))
        for offset in offsets:
            position=result.imagebase+offset-address
            if 0<=position<=len(actual)-4:actual[position:position+4]=expected[position:position+4]
        assert actual==expected,key
    report=dict(original_sha256=SHA,prepared_sha256=hashlib.sha256(fixed).hexdigest(),
        grafter_sha256=hashlib.sha256(grafter.read_bytes()).hexdigest(),
        hooks={k:hex(v) for k,v in HOOKS.items()},branches=branches,normalization=reports,
        original_sections_preserved_except_hook_words=True,hook_count=len(offsets),
        ipa_packaged=False,phone_updated=False,online_enabled=False,player_data_accessed=False)
    (output/'hook-preparation.json').write_text(json.dumps(report,indent=2)+'\n')
    return report


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('binary',type=Path);p.add_argument('grafter',type=Path);p.add_argument('--out',type=Path,required=True)
    a=p.parse_args();print(json.dumps(prepare(a.binary,a.grafter,a.out),indent=2))
