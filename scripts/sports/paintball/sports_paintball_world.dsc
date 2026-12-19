sports_paintball_world:
    debug: false
    type: world
    events:
        on player right clicks block bukkit_priority:lowest:
        - if !<player.has_flag[sports]>:
            - stop
        - define id <player.flag[sports].get[id]>
        - if !<[id].starts_with[sports_paintball]>:
            - stop
        - if <proc[sports_arena_get_status].context[<[id]>]> != normal:
            - stop
        - if <player.has_flag[sports_paintball_out]>:
            - stop
        - determine cancelled passively
        - ratelimit <player> 5t
        - shoot snowball origin:<player.eye_location> speed:2.5 shooter:<player> save:shot
        - flag <entry[shot].shot_entity> sports_paintball_shooter:<player>
        - playsound <player.location> sound:entity.snowball.throw volume:1.5 pitch:1
        # TODO: inspiration from winter_additions.dsc
        ## on player scrolls their hotbar
        ## on inventory click event
        ## on player swaps their itels
        ## etc... be careful this one is NOT a fakeitem, that one is a real item
        ## should be OK for the scroll/swap, but careful for inventory click event, test in game...
        on snowball hits entity:player:
        - if !<context.projectile.has_flag[sports_paintball_shooter]>:
            - stop
        - define victim <context.hit_entity>
        - define shooter <context.projectile.flag[sports_paintball_shooter]>
        - if !<[shooter].has_flag[sports]> || !<[victim].has_flag[sports]>:
            - stop
        - define shooter_team <[shooter].flag[sports].get[team]>
        - define id <[shooter].flag[sports].get[id]>
        - if !<[victim].has_flag[sports]> || <[victim].flag[sports].get[id]> != <[id]>:
            - stop
        - define victim_team <[victim].flag[sports].get[team]>
        - if <[shooter_team]> == <[victim_team]>:
            - stop
        - if !<[id].starts_with[sports_paintball]>:
            - stop
        - if <proc[sports_arena_get_status].context[<[id]>]> != normal:
            - stop
        - if <[victim].flag[sports].get[id]> != <[id]>:
            - stop
        - if <[victim].has_flag[sports_paintball_out]>:
            - stop
        - define extra <proc[sports_arena].context[<[id]>].get[extra_data]>
        - flag <[victim]> sports_paintball_out:true
        - inventory update player:<[victim]>
        - teleport <[victim]> <[extra].get[out_location]>
        - actionbar "<&c>You were hit by <[shooter].name>!" targets:<[victim]>
        - actionbar "<&a>You hit <[victim].name>!" targets:<[shooter]>
        - define teams <proc[sports_arena_teams].context[<[id]>]>
        - define alive <[teams].get[<[victim_team]>].filter_tag[<[filter_value].has_flag[sports_paintball_out].not>]>
        - if <[alive].is_empty>:
            - if <[victim_team]> == red:
                - define winner blue
            - else:
                - define winner red
            - run sports_paintball_round_end def.id:<[id]> def.winner:<[winner]>
