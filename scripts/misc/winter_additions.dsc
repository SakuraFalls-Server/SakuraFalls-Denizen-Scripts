winter_valid_snow_location:
    debug: false
    type: procedure
    definitions: location
    script:
    - if <script[vehicles_config].data_key[whitelisted_blocks].contains[<[location].below.material.name>]>:
        - determine false
    - if <proc[apartments_at].context[<[location]>]> != null:
        - determine false
    - if <[location].regions.filter_tag[<[filter_value].id.starts_with[no_snow]>].get[1].if_null[null]> != null:
        - determine false
    - determine true

winter_snowfall:
    debug: false
    type: world
    events:
        on block forms:
        - if !<context.material.advanced_matches[snow|ice]>:
            - stop
        - if !<proc[winter_valid_snow_location].context[<context.location>].if_null[true]>:
            - determine cancelled
        on player walks:
        - if <context.new_location.simple> == <context.old_location.simple>:
            - stop
        - if !<proc[winter_valid_snow_location].context[<context.old_location>]>:
            - stop
        - if <context.old_location.material.advanced_matches[snow]> && <context.old_location.material.level> > 1:
            - if <util.random_chance[10]>:
                - repeat 8:
                    - define above <context.old_location.above[<[value].add[1]>]>
                    - if <[above].material.name> != air:
                        - stop
                - adjustblock <context.old_location> level:<context.old_location.material.level.sub[1]>
                - ratelimit <player> 1s

winter_snowball:
    debug: false
    type: world
    events:
        on player right clicks snow|snow_block:
        - ratelimit <player> 10t
        - if !<player.item_in_hand.material.name.equals[air].if_null[false]>:
            - stop
        - if <proc[apartments_at].context[<context.location>]> != null:
            - stop
        - if <context.location.regions.filter_tag[<[filter_value].id.starts_with[no_snow]>].get[1].if_null[null]> != null:
            - stop
        - repeat 8:
            - define above <context.location.above[<[value].add[1]>]>
            - if <[above].material.name> != air:
                - stop
        - narrate "<&8>[<&c><&l>!<&8>] <&7>You made a snowball using the snow on the ground!"
        - if <context.location.material.level> == 1:
            - modifyblock <context.location> air
        - else:
            - adjustblock <context.location> level:<context.location.material.level.sub[1]>
        - give slot:hand snowball
        - inventory flag slot:hand snowball_grab:true
        on player scrolls their hotbar:
        - if !<player.inventory.slot[<context.previous_slot>].has_flag[snowball_grab]>:
            - stop
        - take flagged:snowball_grab
        - narrate "<&8>[<&c><&l>!<&8>] <&7>You dropped your snowball!"
        on player swaps items:
        - if <context.offhand.has_flag[snowball_grab]> && <context.offhand.has_flag[snowball_grab]>:
            - take flagged:snowball_grab
            - narrate "<&8>[<&c><&l>!<&8>] <&7>You dropped your snowball!"
        - if <context.main.has_flag[snowball_grab]> && <context.offhand.has_flag[snowball_grab]>:
            - take flagged:snowball_grab
            - narrate "<&8>[<&c><&l>!<&8>] <&7>You dropped your snowball!"
        on player clicks in inventory:
        - if <context.click> == NUMBER_KEY:
            - if <player.item_in_hand.has_flag[snowball_grab]>:
                - determine cancelled passively
                - take slot:hand
                - inventory update
                - narrate "<&8>[<&c><&l>!<&8>] <&7>You dropped your snowball!"
        - if <context.click> == OFF_HAND:
            - narrate hi
        - else if <context.item.has_flag[snowball_grab]> || <context.cursor_item.has_flag[snowball_grab]>:
            - determine cancelled passively
            - take slot:<context.slot>
            - inventory update
            - narrate "<&8>[<&c><&l>!<&8>] <&7>You dropped your snowball!"
        on snowball launched:
        - if <context.projectile.shooter.if_null[null]> == null:
            - stop
        - if !<context.shooter.item_in_hand.has_flag[snowball_grab].if_null[false]>:
            - stop
        - define snowball <context.projectile>
        - flag <[snowball]> snowball_grab:true
        on snowball hits:
        - define snowball <context.projectile>
        - if <context.shooter.if_null[null]> == null:
            - stop
        - if !<[snowball].has_flag[snowball_grab]>:
            - stop
        - if <context.hit_entity.is_npc.if_null[false]>:
            - run winter_easter_egg_npcs def.player:<context.shooter> def.name:<context.hit_entity.name.if_null[false]>
            - stop
        - if !<context.hit_entity.is_player.if_null[false]>:
            - stop
        - define target <context.hit_entity>
        - define shooter <context.shooter>
        - narrate targets:<[target]> "<&8>[<&c><&l>!<&8>] <&7><[shooter].name> hit you using a snowball!"
        - narrate targets:<[shooter]> "<&8>[<&c><&l>!<&8>] <&7>You hit <[target].name> with a snowball!"
        on player drops snowball:
        - if !<context.item.has_flag[snowball_grab]>:
            - stop
        - remove <context.entity>
        - narrate "<&8>[<&c><&l>!<&8>] <&7>You dropped your snowball!"

winter_easter_egg_npcs:
    debug: false
    type: task
    definitions: player|name
    script:
    - if <[player].has_flag[storyboard_atomic]> || <[player].has_flag[textbox_state]>:
        - stop
    - if <[name].ends_with[_marie]>:
        - define random_line <list[Quit it!|Stop!|C<&sq>mon!|Knock it off!|Cut it out!|Whoa!|Hold up!|Enough!|Seriously?!|Not cool!|Chill!|Ouch!|What the heck?|Come on now!].random>
        - ~run textbox_write def.player:<[player]> def.queue:<queue> "def.line3s:* Hey! <[random_line]>" def.avatar_unicode:<script[storyboard_avatar_dump].data_key[marie].get[oof]>
