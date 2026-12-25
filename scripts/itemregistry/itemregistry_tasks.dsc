itemregistry_update_tracker:
    debug: false
    type: task
    definitions: item|new_inventory
    script:
    - define uuid <[item].flag[itemregistry].if_null[null]>
    - if <[uuid]> == null:
        - define attached_player <player.if_null[none]>
        - define message "<&6>[<&2>Item Registry<&6>] <&4>[ERROR] Quitting <queue.script.name> early. <&c>Unknown uuid: uuid was null, for item <[item]>; attached player: <[attached_player]>; new inventory: <[new_inventory]>"
        - announce to_ops <[message]>
        - debug error <[message]>
        - stop
    - define data <map[].with[item].as[<[item]>].with[uuid].as[<[uuid]>].with[inventory].as[<[new_inventory]>]>
    - flag server itemregistry:<server.flag[itemregistry].if_null[<map[]>].with[<[uuid]>].as[<[data]>]>
    - define track_data <server.flag[itemregistry_tracker].if_null[<map[]>].get[<[uuid]>].if_null[<map[]>]>
    - define latest <[track_data].get[latest].if_null[<list[]>].include[<[new_inventory].escaped>].get[-64].to[last]>
    - define all <[track_data].get[all].if_null[<map[]>].with[<[new_inventory].escaped>].as[true]>
    - define track_data <[track_data].with[latest].as[<[latest]>].with[all].as[<[all]>]>
    - flag server itemregistry_tracker:<server.flag[itemregistry_tracker].if_null[<map[]>].with[<[uuid]>].as[<[track_data]>]>
    - define holder_data <server.flag[itemregistry_holders].if_null[<map[]>].get[<[new_inventory].escaped>].if_null[<list[]>]>
    - define holder_data <[holder_data].include[<[uuid]>]>
    - flag server itemregistry_holders:<server.flag[itemregistry_holders].if_null[<map[]>].with[<[new_inventory].escaped>].as[<[holder_data]>]>
    - adjust server save

itemregistry_registered_items_pattern:
    debug: false
    type: procedure
    script:
    - determine <script[itemregistry_config].data_key[registered].separated_by[|]>

itemregistry_generate_item:
    debug: false
    type: task
    definitions: initial_holder|item|cmd
    script:
    - define cmd <[cmd].if_null[0]>
    - if !<material[<[item]>].advanced_matches[<proc[itemregistry_registered_items_pattern]>]>:
        - define message "<&6>[<&2>Item Registry<&6>] <&4>[ERROR] Quitting <queue.script.name> early. <&c>Tried to generate non-registerable item <[item]> with custom model data <[cmd]>; initial holder: <[initial_holder]>"
        - announce to_ops <[message]>
        - debug error <[message]>
        - stop
    - if <[cmd].equals[0].if_null[true]>:
        - define message "<&6>[<&2>Item Registry<&6>] <&4>[ERROR] Quitting <queue.script.name> early. <&c>Tried to generate item <[item]> with custom model data zero (0), which is invalid; initial holder: <[initial_holder]>"
        - announce to_ops <[message]>
        - debug error <[message]>
        - stop
    - define uuid <util.random_uuid>
    - define item <item[<[item]>[custom_model_data=<[cmd]>]]>
    - flag <[item]> itemregistry:<[uuid]>
    - give <[item]> player:<[initial_holder]>
    - ~run itemregistry_update_tracker def.item:<[item]> def.new_inventory:<[initial_holder].inventory>
    - determine <[item]>

itemregistry_matches_known_data:
    debug: false
    type: procedure
    definitions: item|current_inventory
    script:
    - if <[item].custom_model_data.equals[0].if_null[true]>:
        - determine false
    - define uuid <[item].flag[itemregistry].if_null[null]>
    - if <[uuid]> == null:
        - determine false
    - define data <server.flag[itemregistry].get[<[uuid]>].if_null[null]>
    - if <[data]> == null:
        - determine false
    - if <[data].get[item]> != <[item]>:
        - determine false
    - determine <[current_inventory].equals[<[data].get[inventory]>]>

itemregistry_adjust_actual_item:
    debug: false
    type: task
    definitions: uuid|new_item
    script:
    - flag <[new_item]> itemregistry:<[uuid]>
    - define data <server.flag[itemregistry].get[<[uuid]>].if_null[null]>
    - if <[data]> == null:
        - define attached_player <player.if_null[none]>
        - define message "<&6>[<&2>Item Registry<&6>] <&4>[ERROR] Quitting <queue.script.name> early. <&c>This item is not registered - <[new_item]>; attached player: <[attached_player]>."
        - announce to_ops <[message]>
        - debug error <[message]>
        - stop
    - define data <[data].with[item].as[<[new_item]>]>
    - flag server itemregistry:<server.flag[itemregistry].if_null[<map[]>].with[<[uuid]>].as[<[data]>]>
    - adjust server save

itemregistry_print_licenses:
    debug: false
    type: task
    definitions: player|inventory
    script:
    - narrate targets:<[player]> format:formats_prefix "Scanning <[inventory]>"
    - define count 0
    - foreach <[inventory].map_slots> key:slot as:item:
        - if <[item].has_flag[itemregistry]>:
            - narrate targets:<[player]> "<&6>License found at slot=<[slot]>, item is <&f>'<[item].display.if_null[<[item].material.name>]><&f>'"
            - narrate targets:<[player]> "<&e>License ID is <[item].flag[itemregistry]>"
            - if <[player].has_permission[itemregistry.menu]>:
                - clickable save:details usages:1 until:1m:
                    - run itemregistry_menu_actions def.player:<[player]> def.item:<[item]>
                - narrate targets:<[player]> <element[<&a><&l>[ VIEW DETAILS ]].on_click[<entry[details].command>]>
                - narrate targets:<[player]> <&f>
            - define count <[count].add[1]>
    - if <[count]> == 0:
        - narrate targets:<[player]> "<&7>No licensed items found."
    - else:
        - narrate targets:<[player]> "<&7>Found <&e><[count]> items<&7>."
    - narrate targets:<[player]> <&f>

itemregistry_revoke_license:
    debug: false
    type: task
    definitions: uuid
    script:
    - define data <server.flag[itemregistry].get[<[uuid]>].if_null[null]>
    - if <[data]> == null:
        - define attached_player <player.if_null[none]>
        - define message "<&6>[<&2>Item Registry<&6>] <&4>[ERROR] Quitting <queue.script.name> early. <&c>This item is not registered - <[uuid]>; attached player: <[attached_player]>."
        - announce to_ops <[message]>
        - debug error <[message]>
        - stop
    - flag server itemregistry:<server.flag[itemregistry].exclude[<[uuid]>]>
    - adjust server save
    - define item <[data].get[item]>
    - define inventory <[data].get[inventory]>
    - if <[inventory].inventory_type> != player:
        - if <[inventory].location.if_null[null]> != null:
            - chunkload <[inventory].location.chunk> duration:10s
            - wait 1t
            - define inventory <[inventory].location.inventory>
        - if <[inventory].location.if_null[null]> == null:
            - stop
    - if <[inventory].contains_item[<[item]>]>:
        - take item:<[item]> from:<[inventory]>

itemregistry_resync:
    debug: false
    type: task
    speed: 1
    script:
    - if <server.has_flag[itemregistry_resync]> || <server.has_flag[itemregistry_clean]>:
        - narrate "<&c>No resync allowed while resync or cleaning already."
        - stop
    - flag server itemregistry_resync:true
    - define message "<&6>[<&2>Item Registry<&6>] <&e>Resynchronizing Item Registry. <tern[<player.if_null[null].equals[null].not>].pass[(started by <player.name>)].fail[<empty>]>"
    - announce to_ops <[message]>
    - debug log <[message]>
    - foreach <server.flag[itemregistry].if_null[<map[]>]> key:uuid as:data:
        - define item <[data].get[item]>
        - define inventory <[data].get[inventory].if_null[null]>
        - if <[inventory].inventory_type> != player:
            - if <[inventory].location.if_null[null]> != null:
                - chunkload <[inventory].location.chunk> duration:10s
                - wait 1t
                - define inventory <[inventory].location.inventory>
            - if <[inventory].location.if_null[null]> == null:
                - ~run itemregistry_revoke_license def.uuid:<[uuid]>
                - define message "<&6>[<&2>Item Registry<&6>] <&e>Inventory null, likely broken container (uuid <[uuid]>). Revoking license."
                - announce to_ops <[message]>
                - debug log <[message]>
                - wait 1t
        - if !<[inventory].contains_item[<[item]>]>:
            - wait 1t
            - if !<[inventory].contains_item[<[item]>]>:
                - if <[inventory].inventory_type> == PLAYER:
                    - define player_maybe <player[<[inventory].escaped.substring[28,63].if_null[null]>].if_null[null]>
                    - if <[player_maybe].if_null[null]> == null || !<[player_maybe].is_online>:
                        - define message "<&6>[<&2>Item Registry<&6>] <&e>Skipping resync for offline/missing holder <[inventory]> (uuid <[uuid]>). Manual restore required."
                        - announce to_ops <[message]>
                        - debug log <[message]>
                        - foreach next
                - if <[inventory].can_fit[<[item]>]>:
                    - give <[item]> to:<[inventory]>
                    - define message "<&6>[<&2>Item Registry<&6>] <&e>Resynced item <[item]> for <[inventory]>."
                    - announce to_ops <[message]>
                    - debug log <[message]>
    - flag server itemregistry_resync:!
    - define message "<&6>[<&2>Item Registry<&6>] <&e>Completed resync."
    - announce to_ops <[message]>
    - debug log <[message]>

itemregistry_clean:
    debug: false
    type: task
    speed: 1
    script:
    - if <server.has_flag[itemregistry_resync]> || <server.has_flag[itemregistry_clean]>:
        - narrate "<&c>No clean allowed while resync or cleaning already."
        - stop
    - flag server itemregistry_clean:true
    - define message "<&6>[<&2>Item Registry<&6>] <&e>Cleaning Item Registry. <tern[<player.if_null[null].equals[null].not>].pass[(started by <player.name>)].fail[<empty>]>"
    - announce to_ops <[message]>
    - debug log <[message]>
    - foreach <server.flag[itemregistry].if_null[<map[]>]> key:uuid as:data:
        - define item <[data].get[item]>
        - define inventory <[data].get[inventory].if_null[null]>
        - if <[inventory].inventory_type> != player:
            - if <[inventory].location.if_null[null]> != null:
                - chunkload <[inventory].location.chunk> duration:10s
                - wait 1t
                - define inventory <[inventory].location.inventory>
            - if <[inventory].location.if_null[null]> == null:
                - ~run itemregistry_revoke_license def.uuid:<[uuid]>
                - define message "<&6>[<&2>Item Registry<&6>] <&e>Inventory null, likely broken container (uuid <[uuid]>). Revoking license."
                - announce to_ops <[message]>
                - debug log <[message]>
                - wait 1t
    - flag server itemregistry_clean:!
    - define message "<&6>[<&2>Item Registry<&6>] <&e>Completed clean."
    - announce to_ops <[message]>
    - debug log <[message]>

itemregistry_menu:
    debug: false
    type: task
    definitions: player|page
    script:
    - if !<[player].has_permission[itemregistry.menu]>:
        - stop
    - define page <[page].if_null[0]>
    - define contents <map[]>
    - define itemregistry <server.flag[itemregistry].values.sort_by_value[get[item].display].if_null[<list[]>]>
    - if <[itemregistry].is_empty>:
        - narrate targets:<[player]> "<&c>The Item Registry is empty!"
        - stop
    - define sublist <[itemregistry].get[<[page].mul[18].add[1]>].to[<[page].add[1].mul[18]>].if_null[<list[]>]>
    - if <[page].add[1].mul[18]> < <[itemregistry].size>:
        - define next_button <item[ender_eye[display=<&2><&gt><&gt>]]>
        - definemap content_entry:
            51:
                item: <[next_button]>
                script: itemregistry_menu
                definitions:
                    player: <[player]>
                    page: <[page].add[1]>
        - define contents <[contents].include[<[content_entry]>]>
    - if <[page]> > 0:
        - define previous_button <item[ender_pearl[display=<&2><&lt><&lt>]]>
        - definemap content_entry:
            49:
                item: <[previous_button]>
                script: itemregistry_menu
                definitions:
                    player: <[player]>
                    page: <[page].sub[1]>
        - define contents <[contents].include[<[content_entry]>]>
    - foreach <[sublist]> as:data:
        - define item_button <[data].get[item]>
        - define inventory <[data].get[inventory]>
        - define player_maybe <player[<[inventory].escaped.substring[28,63].if_null[null]>].if_null[null]>
        - define location <tern[<[inventory].inventory_type.equals[PLAYER]>].pass[Held by <[player_maybe].name>].fail[At <[inventory].location.simple.if_null[unknown]>]>
        - define lore <list[<&6>License ID: <&f><[data].get[uuid]>|<&6>Item: <&f><[data].get[item].material.name>,<[data].get[item].custom_model_data>|<&6>Location: <&f><[location]>]>
        - define is_nuked <[inventory].contains_item[<[data].get[item]>].not>
        - if <[is_nuked]>:
            - define lore <[lore].include[<&c>NUKED]>
        - adjust def:item_button lore:<[lore]>
        - define contents <[contents].with[<[loop_index].add[9]>].as[<map[].with[item].as[<[item_button]>].with[script].as[itemregistry_menu_actions].with[definitions].as[<map[].with[player].as[<[player]>].with[item].as[<[data].get[item]>]>]>]>
    - run menu_open def.player:<[player]> def.title:<&f>邑<&sp>邑邑邑邑酕<&a><&sp><&b><&sp><&e><&sp> def.size:54 def.contents:<[contents]>

itemregistry_menu_actions:
    debug: false
    type: task
    definitions: player|item
    script:
    - if !<[player].has_permission[itemregistry.menu]>:
        - stop
    - inventory close player:<[player]>
    - define data <server.flag[itemregistry].get[<[item].flag[itemregistry]>]>
    - define inventory <[data].get[inventory]>
    - define player_maybe <player[<[inventory].escaped.substring[28,63].if_null[null]>].if_null[null]>
    - define location <tern[<[inventory].inventory_type.equals[PLAYER]>].pass[Held by <[player_maybe].name>].fail[At <[inventory].location.simple>]>
    - narrate targets:<[player]> <&f>
    - narrate targets:<[player]> format:formats_prefix "Item <&f><[item].display.if_null[<[item].material.name>]><&7>:"
    - narrate targets:<[player]> "<&6>License ID: <&f><[data].get[uuid]>"
    - narrate targets:<[player]> "<&6>Item: <&f><[data].get[item].material.name>,<[data].get[item].custom_model_data>"
    - narrate targets:<[player]> "<&6>Location: <&f><[location]>"
    - narrate targets:<[player]> <&f>
    - if <[player].has_permission[itemregistry.update]>:
        #
        - clickable save:revoke_confirm usages:1 until:1m:
            - clickable save:revoke usages:1 until:1m:
                - ~run itemregistry_revoke_license def.uuid:<[data].get[uuid]>
                - narrate targets:<[player]> format:formats_prefix "Revoked license <[data].get[uuid]>."
            - narrate targets:<[player]> "<&c>Are you sure? There is <&4>no way to undo this<&c>."
            - narrate targets:<[player]> <element[<&4><&l>[ I UNDERSTAND ]].on_click[<entry[revoke].command>]>
        - narrate targets:<[player]> <element[<&c><&l>[ REVOKE LICENSE ]].on_click[<entry[revoke_confirm].command>]>
    - if <[player].is_op>:
        #
        - clickable save:duplicate usages:1 until:1m:
            - ~run itemregistry_generate_item def.initial_holder:<[player]> def.item:<[data].get[item].material.name> def.cmd:<[data].get[item].custom_model_data> save:item
            - define item <entry[item].created_queue.determination.get[1]>
            - define new_item <[data].get[item]>
            - flag <[new_item]> itemregistry:<[item].flag[itemregistry]>
            - take item:<[item]> player:<[player]>
            - ~run itemregistry_adjust_actual_item def.uuid:<[item].flag[itemregistry]> def.new_item:<[new_item]>
            - give <[new_item]> player:<[player]>
            - narrate targets:<[player]> format:formats_prefix "Duplicated item <&f>'<[data].get[item].display.if_null[<[data].get[item].material.name>]><&f>'<&7>."
        - narrate targets:<[player]> <element[<&c><&l>[ DUPLICATE ITEM ] <&4>OP only].on_click[<entry[duplicate].command>]>
        #
        - clickable save:give usages:1 until:1m:
            - give <[data].get[item]> player:<[player]>
            - narrate targets:<[player]> format:formats_prefix "Gave you <&f>'<[data].get[item].display.if_null[<[data].get[item].material.name>]><&f>'<&7>."
        - narrate targets:<[player]> <element[<&c><&l>[ GIVE ITEM ] <&4>OP only].on_click[<entry[give].command>]>
        #
        - clickable save:update_confirm usages:1 until:1m:
            - if <[player].item_in_hand.flag[itemregistry].equals[<[data].get[uuid]>].not.if_null[true]>:
                - narrate targets:<[player]> "<&c>You are not updating this item correctly! First, obtain the licensed item from the current holder, change what you want, and while holding it re-use this operation."
                - stop
            - clickable save:update usages:1 until:1m:
                - if <[player].item_in_hand.flag[itemregistry].equals[<[data].get[uuid]>].not.if_null[true]>:
                    - narrate targets:<[player]> "<&c>You are not updating this item correctly! First, obtain the licensed item from the current holder, change what you want, and while holding it re-use this operation."
                    - stop
                - ~run itemregistry_adjust_actual_item def.uuid:<[data].get[uuid]> def.new_item:<[player].item_in_hand>
                - narrate targets:<[player]> format:formats_prefix "Adjusted licensed item <[data].get[uuid]>."
            - narrate targets:<[player]> "<&c>Are you sure? There is <&4>no way to undo this<&c>."
            - narrate targets:<[player]> <element[<&4><&l>[ I UNDERSTAND ]].on_click[<entry[update].command>]>
        - narrate targets:<[player]> <element[<&c><&l>[ UPDATE ITEM ] <&4>OP only].on_click[<entry[update_confirm].command>]>
    - narrate targets:<[player]> <&f>

itemregistry_trace_nicer_format:
    debug: false
    type: procedure
    definitions: escaped_inventory
    script:
    - define inventory <[escaped_inventory].unescaped>
    - if <[inventory].inventory_type.equals[PLAYER]>:
        - define uuid <[inventory].escaped.substring[28,63].if_null[null]>
        - determine <&hover[uuid=<[uuid]>].type[SHOW_TEXT]>player=<player[<[uuid]>].name.if_null[null]><&end_hover>
    - else:
        - determine at=<[inventory].location.simple>

itemregistry_trace_item:
    debug: false
    type: task
    definitions: player|uuid
    script:
    - if !<server.flag[itemregistry_tracker].contains[<[uuid]>].if_null[false]>:
        - narrate targets:<[player]> "<&c>No hold history for item <[uuid]>."
        - stop
    - define data <server.flag[itemregistry_tracker].get[<[uuid]>]>
    - narrate targets:<[player]> "<&6>[<&2>Item Registry<&6>]"
    - narrate targets:<[player]> "<&7>Latest 8 locations for item '<[uuid]>' (1st = latest):"
    - narrate targets:<[player]> <[data].get[latest].get[-8].to[last].parse_tag[<proc[itemregistry_trace_nicer_format].context[<[parse_value]>]>].reverse.formatted>
    - narrate targets:<[player]> "<&7>All known locations for this item:"
    - narrate targets:<[player]> <[data].get[all].keys.parse_tag[<proc[itemregistry_trace_nicer_format].context[<[parse_value]>]>].formatted>

itemregistry_trace_list:
    debug: false
    type: task
    definitions: player|inventory|page
    script:
    - define page <[page].if_null[0]>
    - define data <server.flag[itemregistry_holders].get[<[inventory].escaped>].if_null[<list[]>]>
    - if <[data].is_empty>:
        - narrate targets:<[player]> "<&c>No hold history for <[inventory]>."
        - stop
    - define max_page <[data].size.div_int[8]>
    - if <[page]> < 0 || <[page]> > <[max_page]>:
        - narrate targets:<[player]> "<&c>Pick a page between 1 and <[max_page].add[1]>."
        - stop
    - define uuids <[data].get[<[page].mul[8].add[1]>].to[<[page].add[1].mul[8]>]>
    - narrate targets:<[player]> "<&6>[<&2>Item Registry<&6>] <&7>Trace <[inventory]>"
    - foreach <[uuids]> as:uuid:
        - define item <server.flag[itemregistry].if_null[<map[]>].get[<[uuid]>].get[item].if_null[null]>
        - if <[item]> == null:
            - narrate "<&6><[uuid]> <&c>was deleted"
            - foreach next
        - clickable save:uuid_button usages:1 until:1m:
            - run itemregistry_trace_item def.player:<[player]> def.uuid:<[uuid]>
        - narrate targets:<[player]> <element[<&6><[uuid]>=<&f><[item].display.if_null[<[item].material.name>]>].on_click[<entry[uuid_button].command>]>
    - narrate targets:<[player]> "<&7>page <[page].add[1]>/<[max_page].add[1]> <&8>(click to view an item in detail)"
