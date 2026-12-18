sports_paintball_join:
    debug: false
    type: task
    definitions: id|player|team
    script:
    - define extra <proc[sports_arena].context[<[id]>].get[extra_data]>
    - if <[team]> == red:
        - teleport <[player]> <[extra].get[red_start]>
    - else if <[team]> == blue:
        - teleport <[player]> <[extra].get[blue_start]>
    - fakeitem glistening_melon_slice slot:1 players:<[player]>
    - define count <proc[sports_arena_player_count].context[<[id]>]>
    - if <[count]> == 2:
        - define teams <proc[sports_arena_teams].context[<[id]>]>
        - repeat 3:
        # i think i added a visble countdown for the players to see when the game starts
            - title targets:<[teams].get[red].include[<[teams].get[blue]>]> title:<&6><element[3].sub[<[value].sub[1]>]> fade_in:0 fade_out:0 stay:1s
            - wait 1s
        - if <proc[sports_arena_player_count].context[<[id]>]> < 2:
            - stop
        - run sports_paintball_restart_game def.id:<[id]> def.reset:true
    - if <[count]> <2:
        - run sports_paintball_idle_game def.id:<[id]>


# changed everything to blue, removed glow, added fake item and remove fake item (i think i did it right)
sports_paintball_leave:
    debug: false
    type: task
    definitions: id|player
    script:
    - define extra <proc[sports_arena].context[<[id]>].get[extra_data]>
    - fakeitem air slot:1 players:<[player]>
    - teleport <[player]> <[extra].get[exit]>
    - glow <[player]> reset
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
    - define data <server.flag[sports_paintball_data].if_null[<map[]>].get[<[id]>].if_null[<map[round=0;red_wins=0;blue_wins=0]>]>
    # tracking the round now
    - if <[reset].if_null[false]>:
        - define round 1
        - define data <map[round=1;red_wins=0;blue_wins=0]>
    - else:
        - define round <[data].get[round].add[1]>
        - define data <[data].with[round].as[<[round]>]>
    - flag server sports_paintball_data:<server.flag[sports_paintball_data].if_null[<map[]>].with[<[id]>].as[<[data]>]>
    # reset players for the round, removes the out factor, gives melon, and tps them to team
    - foreach <[all_players]> as:player:
        - flag <[player]> sports_paintball_out:!
        - fakeitem glistening_melon_slice slot:1 players:<[player]>
        - teleport <[player]> <[extra].get[<[player].flag[sports].get[team]>_start]>
    - run sports_arena_set_status def.id:<[id]> def.status:normal
    - narrate targets:<[teams].get[red].include[<[teams].get[blue]>]> format:formats_prefix "Next round... Round <[round]>/6."
    - title targets:<[teams].get[red].include[<[teams].get[blue]>]> "title:<&e> Round <[round]>/6" fade_in:0 fade_out:0 stay:1s
    - playsound <[teams].get[red].include[<[teams].get[blue]>]> sound:BLOCK_NOTE_BLOCK_PLING pitch:1 volume:30

sports_paintball_idle_game:
    debug: false
    type: task
    definitions: id
    script:
    - define extra <proc[sports_arena].context[<[id]>].get[extra_data]>
    - define teams <proc[sports_arena_teams].context[<[id]>]>
    - run sports_arena_set_status def.id:<[id]> def.status:waiting
    - teleport <[teams].get[red].include[<[teams].get[blue]>]> <[extra].get[red_start]>
    - narrate targets:<[teams].get[red].include[<[teams].get[blue]>]> format:formats_prefix "Not enough players. Waiting..."
    - title targets:<[teams].get[red].include[<[teams].get[blue]>]> title:<&7>Waiting fade_in:0 fade_out:0 stay:3s
    - playsound <[teams].get[red].include[<[teams].get[blue]>]> sound:BLOCK_NOTE_BLOCK_HAT pitch:1 volume:30

# keeping scoring
sports_paintball_score_goal:
    debug: false
    type: task
    definitions: id|team
    script:
    - run sports_arena_set_status def.id:<[id]> def.status:goal
    - define teams <proc[sports_arena_teams].context[<[id]>]>
    - if <[team]> == red:
        - title targets:<[teams].get[red].include[<[teams].get[blue]>]> "title:<&c>Point for Red" fade_in:0 fade_out:0 stay:2s
        - narrate targets:<[teams].get[red].include[<[teams].get[blue]>]> format:formats_prefix "<&c>Red team <&7>scored a point!"
    - if <[team]> == blue:
        - title targets:<[teams].get[red].include[<[teams].get[blue]>]> "title:<&9>Point for Blue" fade_in:0 fade_out:0 stay:2s
        - narrate targets:<[teams].get[red].include[<[teams].get[blue]>]> format:formats_prefix "<&9>Blue team <&7>scored a point!"
    - playsound <[teams].get[red].include[<[teams].get[blue]>]> sound:BLOCK_NOTE_BLOCK_PLING pitch:2 volume:30
    - playsound <[teams].get[red].include[<[teams].get[blue]>]> sound:ENTITY_FIREWORK_ROCKET_TWINKLE_FAR pitch:1 volume:30
    - wait 3s
    - run sports_paintball_restart_game def.id:<[id]>