sports_paintball_save_first_slot:
    debug: false
    type: task
    definitions: player
    script:
    - if !<[player].has_flag[sports_paintball_first_slot]>:
        - flag <[player]> sports_paintball_first_slot:<[player].inventory.slot[1].if_null[<item[air]>]>
        - flag <[player]> sports_paintball_first_slot_restore:<[player].inventory.slot[1].if_null[<item[air]>]>
        - adjust server save
        - adjust <[player]> item_slot:1

sports_paintball_load_first_slot:
    debug: false
    type: task
    definitions: player
    script:
    - if <[player].has_flag[sports_paintball_first_slot]>:
        - inventory set slot:1 origin:<[player].flag[sports_paintball_first_slot]> destination:<[player].inventory>
        - flag <[player]> sports_paintball_first_slot:!
        - adjust server save

sports_paintball_give_gun:
    debug: false
    type: task
    definitions: player
    script:
    - inventory set slot:1 origin:<item[iron_horse_armor[display=<&b>Paintball Gun]]> destination:<[player].inventory>

sports_paintball_take_gun:
    debug: false
    type: task
    definitions: player
    script:
    - inventory set slot:1 origin:air destination:<[player].inventory>

sports_paintball_join:
    debug: false
    type: task
    definitions: id|player|team
    script:
    - run sports_paintball_save_first_slot def.player:<[player]>
    - define extra <proc[sports_arena].context[<[id]>].get[extra_data]>
    - if <proc[sports_arena_get_status].context[<[id]>]> == waiting:
        - if <[team]> == red:
            - teleport <[player]> <[extra].get[red_start]>
        - else if <[team]> == blue:
            - teleport <[player]> <[extra].get[blue_start]>
    - else:
        - teleport <[player]> <[extra].get[out_location]>
    - define count <proc[sports_arena_player_count].context[<[id]>]>
    - if <[count]> == 2:
        - define teams <proc[sports_arena_teams].context[<[id]>]>
        - repeat 3:
            - title targets:<[teams].get[red].include[<[teams].get[blue]>]> title:<&6><element[3].sub[<[value].sub[1]>]> fade_in:0 fade_out:0 stay:1s
            - wait 1s
        - if <proc[sports_arena_player_count].context[<[id]>]> < 2:
            - stop
        - run sports_paintball_restart_game def.id:<[id]> def.reset:true
    - if <[count]> < 2:
        - run sports_paintball_idle_game def.id:<[id]>

sports_paintball_leave:
    debug: false
    type: task
    definitions: id|player
    script:
    - define extra <proc[sports_arena].context[<[id]>].get[extra_data]>
    - flag <[player]> sports_paintball_out:!
    - run sports_paintball_take_gun def.player:<[player]>
    - teleport <[player]> <[extra].get[exit]>
    - glow <[player]> reset
    - run sports_paintball_load_first_slot def.player:<[player]>
    - if <proc[sports_arena_get_status].context[<[id]>]> == normal:
        - if <proc[sports_arena_player_count].context[<[id]>]> <= 1:
            - run sports_paintball_idle_game def.id:<[id]>

sports_paintball_redistribute:
    debug: false
    type: task
    definitions: id|player|from|to
    script:
    - define extra <proc[sports_arena].context[<[id]>].get[extra_data]>
    - if <[to]> == red:
        - teleport <[player]> <[extra].get[red_start]>
        - narrate targets:<[player]> format:formats_prefix "You were automatically moved to the red team because the blue team had too many players." color:yellow
    - else if <[to]> == blue:
        - teleport <[player]> <[extra].get[blue_start]>
        - narrate targets:<[player]> format:formats_prefix "You were automatically moved to the blue team because the red team had too many players." color:yellow

sports_paintball_restart_game:
    debug: false
    type: task
    definitions: id|reset
    script:
    - define arena <proc[sports_arena].context[<[id]>]>
    - define extra <[arena].get[extra_data]>
    - run sports_arena_redistribute def.id:<[id]>
    - define teams <proc[sports_arena_teams].context[<[id]>]>
    - define all_players <[teams].get[red].include[<[teams].get[blue]>]>
    - define round_data <[extra].get[round_data].if_null[<map[round=0;red_wins=0;blue_wins=0]>]>
    - if <[reset].if_null[false]>:
        - define round 1
        - define round_data <map[round=1;red_wins=0;blue_wins=0]>
    - else:
        - define round <[round_data].get[round].add[1]>
        - define round_data <[round_data].with[round].as[<[round]>]>
    - define extra <[extra].with[round_data].as[<[round_data]>]>
    - run sports_arena_update_property def.id:<[id]> def.property:extra_data def.new_value:<[extra]>
    - foreach <[all_players]> as:player:
        - flag <[player]> sports_paintball_out:!
        - run sports_paintball_give_gun def.player:<[player]>
        - teleport <[player]> <[extra].get[<[player].flag[sports].get[team]>_start]>
    - run sports_arena_set_status def.id:<[id]> def.status:normal
    - if <[round]> > 6:
        - define round_text "Sudden Death!"
    - else:
        - define round_text "Round <[round]>/6"
    - narrate targets:<[all_players]> format:formats_prefix <[round_text]>
    - title targets:<[all_players]> title:<&e><[round_text]> fade_in:0 fade_out:0 stay:1s
    - playsound <[all_players]> sound:BLOCK_NOTE_BLOCK_PLING pitch:1 volume:30

sports_paintball_idle_game:
    debug: false
    type: task
    definitions: id
    script:
    - define extra <proc[sports_arena].context[<[id]>].get[extra_data]>
    - define teams <proc[sports_arena_teams].context[<[id]>]>
    - define all_players <[teams].get[red].include[<[teams].get[blue]>]>
    - run sports_arena_set_status def.id:<[id]> def.status:waiting
    - foreach <[all_players]> as:player:
        - flag <[player]> sports_paintball_out:!
        - run sports_paintball_take_gun def.player:<[player]>
    - teleport <[teams].get[red].include[<[teams].get[blue]>]> <[extra].get[red_start]>
    - narrate targets:<[all_players]> format:formats_prefix "Not enough players. Waiting..."
    - title targets:<[all_players]> title:<&7>Waiting fade_in:0 fade_out:0 stay:3s
    - playsound <[all_players]> sound:BLOCK_NOTE_BLOCK_HAT pitch:1 volume:30
    - define round_data <map[round=1;red_wins=0;blue_wins=0]>
    - define extra <[extra].with[round_data].as[<[round_data]>]>
    - run sports_arena_update_property def.id:<[id]> def.property:extra_data def.new_value:<[extra]>

sports_paintball_round_end:
    debug: false
    type: task
    definitions: id|winner
    script:
    - run sports_arena_set_status def.id:<[id]> def.status:goal
    - define arena <proc[sports_arena].context[<[id]>]>
    - define extra <[arena].get[extra_data]>
    - define teams <proc[sports_arena_teams].context[<[id]>]>
    - define all_players <[teams].get[red].include[<[teams].get[blue]>]>
    - define round_data <[extra].get[round_data].if_null[<map[round=0;red_wins=0;blue_wins=0]>]>
    - define win_key <[winner]>_wins
    - define round_data <[round_data].with[<[win_key]>].as[<[round_data].get[<[win_key]>].add[1]>]>
    - define extra <[extra].with[round_data].as[<[round_data]>]>
    - run sports_arena_update_property def.id:<[id]> def.property:extra_data def.new_value:<[extra]>
    - if <[winner]> == red:
        - title targets:<[all_players]> "title:<&c>Red team wins the round!" fade_in:0 fade_out:0 stay:2s
        - narrate targets:<[all_players]> format:formats_prefix "<&c>Red team <&7>wins round <[round_data].get[round]>!"
    - else:
        - title targets:<[all_players]> "title:<&9>Blue team wins the round!" fade_in:0 fade_out:0 stay:2s
        - narrate targets:<[all_players]> format:formats_prefix "<&9>Blue team <&7>wins round <[round_data].get[round]>!"
    - playsound <[all_players]> sound:BLOCK_NOTE_BLOCK_PLING pitch:2 volume:30
    - playsound <[all_players]> sound:ENTITY_FIREWORK_ROCKET_TWINKLE_FAR pitch:1 volume:30
    - wait 3s
    - if <[round_data].get[round]> >= 6:
        - define red_wins <[round_data].get[red_wins]>
        - define blue_wins <[round_data].get[blue_wins]>
        - if <[red_wins]> == <[blue_wins]>:
            - narrate targets:<[all_players]> format:formats_prefix "<&7>It's a tie! <&e>Sudden Death!"
            - title targets:<[all_players]> "title:<&e>Sudden Death!" fade_in:0 fade_out:0 stay:3s
            - wait 2s
            - run sports_paintball_restart_game def.id:<[id]>
            - stop
        - if <[red_wins]> > <[blue_wins]>:
            - narrate targets:<[all_players]> format:formats_prefix "<&c>Red team <&7>wins the match! (<[red_wins]>-<[blue_wins]>)"
            - title targets:<[all_players]> "title:<&c>Red wins!" fade_in:0 fade_out:0 stay:3s
        - else if <[blue_wins]> > <[red_wins]>:
            - narrate targets:<[all_players]> format:formats_prefix "<&9>Blue team <&7>wins the match! (<[blue_wins]>-<[red_wins]>)"
            - title targets:<[all_players]> "title:<&9>Blue wins!" fade_in:0 fade_out:0 stay:3s
        - wait 2s
        - foreach <[all_players]> as:player:
            - run sports_arena_leave def.id:<[id]> def.player:<[player]>
        - define round_data <map[round=1;red_wins=0;blue_wins=0]>
        - define extra <[extra].with[round_data].as[<[round_data]>]>
        - run sports_arena_update_property def.id:<[id]> def.property:extra_data def.new_value:<[extra]>
        - run sports_arena_set_status def.id:<[id]> def.status:waiting
    - else:
        - run sports_paintball_restart_game def.id:<[id]>
