sports_paintball_world:
    debug: false
    type: world
    events:
        on player right clicks block:
        - if !<player.has_flag[sports]>:
            - stop
        - define id <player.flag[sports].get[id]>
        - if !<[id].starts_with[sports_paintball]>:
            - stop
        - if <proc[sports_arena_get_status].context[<[id]>]> != normal:
            - stop
        - if <player.has_flag[sports_paintball_out]>:
            - stop
        - ratelimit <player> 5t
        - shoot snowball origin:<player.eye_location> speed:2.5 shooter:<player> save:shot
        - flag <entry[shot].shot_entity> paintball_shooter:<player>
        - playsound <player.location> sound:entity.snowball.throw volume:1.5 pitch:1

        on snowball hits entity:player:
        - if !<context.projectile.has_flag[paintball_shooter]>:
            - stop
        - define victim <context.hit_entity>
        - define shooter <context.projectile.flag[paintball_shooter]>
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
        - fakeitem air slot:1 players:<[victim]>
        - teleport <[victim]> <[extra].get[exit]>
        - actionbar  "<&c>You were hit by <[shooter].name>!" targets:<[victim]>
        - actionbar "<&a>You hit <[victim].name>!" targets:<[shooter]>
        - define teams <proc[sports_arena_teams].context[<[id]>]>
        - define alive <[teams].get[<[victim_team]>].filter[has_flag[sports_paintball_out].not]>
        - if <[alive].is_empty>:
            - if <[victim_team]> == red:
                - define winner blue
            - else:
                - define winner red
            - run sports_paintball_round_end def.id:<[id]> def.winner:<[winner]>