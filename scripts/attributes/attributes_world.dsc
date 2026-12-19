# Attributes Listeners

attributes_cardio_world:
    type: world
    debug: false
    events:
        on player walks:
        - if <context.old_location.simple> == <context.new_location.simple>:
            - stop
        - if <player.has_flag[stroll_speed]>:
            - stop
        - ratelimit <player> <script[attribute_cardio_data].data_key[ratelimit]>t
        - define cardio_stat <proc[attribute_percent_cardio_getter].context[<player>]>
        - if <[cardio_stat]> > 100:
            - define final <script[attribute_cardio_data].data_key[at_max_percent]>
        - else:
            - define final <element[0.2].add[<script[attribute_cardio_data].data_key[at_max_percent].mul[<[cardio_stat].div[100]>]>]>
        - define jump_boost_contribution 0
        - if <player.flag[attribute_jump].if_null[0]> >= <script[attribute_acro_data].data_key[max]>:
            - define jump_boost_contribution <script[attribute_acro_data].data_key[at_max_precent].add[1]>
        - if <player.flag[attribute_jump].if_null[0]> >= <script[attribute_acro_data].data_key[max].div[2]>:
            - define jump_boost_contribution <script[attribute_acro_data].data_key[at_fifty_precent].add[1]>
        - define final <[final].add[<script[attribute_acro_data].data_key[bump_speed_multiplier].mul[<[jump_boost_contribution]>]>]>
        - adjust <player> walk_speed:<[final]>

attributes_swim_world:
    type: world
    debug: false
    events:
        on player walks:
        - ratelimit <player> <script[attribute_swim_data].data_key[ratelimit]>t
        - if <context.new_location.material.advanced_matches[water]>:
            - define swim_stat <proc[attribute_percent_swim_getter].context[<player>]>
            - if <[swim_stat]> >= 100:
                - cast dolphins_grace duration:1 amplifier:<script[attribute_swim_data].data_key[at_max_precent]> <player> hide_particles no_ambient no_icon
            - else if <[swim_stat]> >= 50:
                - cast dolphins_grace duration:1 amplifier:<script[attribute_swim_data].data_key[at_fifty_precent]> <player> hide_particles no_ambient no_icon

attributes_acro_world:
    type: world
    debug: false
    events:
        on player jumps:
            # Rate limit so spam jumping under a block doesn't work
            - ratelimit <player> <script[attribute_acro_data].data_key[ratelimit]>t
            - if <player.flag[attribute_jump].if_null[0]> >= <script[attribute_acro_data].data_key[max]>:
                - cast jump duration:99999 amplifier:<script[attribute_acro_data].data_key[at_max_precent]> <player> hide_particles no_ambient no_icon
                - stop
            - flag <player> attribute_jump:<player.flag[attribute_jump].if_null[0].add[1]>
            - if <player.flag[attribute_jump].if_null[0]> >= <script[attribute_acro_data].data_key[max].div[2]>:
                - cast jump duration:99999 amplifier:<script[attribute_acro_data].data_key[at_fifty_precent]> <player> hide_particles no_ambient no_icon
            - else:
                - cast jump remove <player>