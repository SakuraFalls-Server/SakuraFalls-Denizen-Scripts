# use in PAPI: %denizen_<proc[timebar_format]>%
timebar_format:
    debug: false
    type: procedure
    script:
    - if <script[timebar_worlds].data_key[<player.location.world.name>].if_null[null]> == null:
        - determine <empty>
    - define time <server.flag[timebar_time].if_null[<util.time_now>]>
    # typical format
    - define result "<&6>☀ <&f><[time].format[HH:mm, E.]>"
    # dawn, morning, noon, afternoon, evening, night
    - define period Dawn
    - if <[time].hour> < 6 || <[time].hour> >= 22:
        - define period Night
    - else if <[time].hour> < 12:
        - define period Morning
    - else if <[time].hour> < 15:
        - define period Noon
    - else if <[time].hour> < 18:
        - define period Afternoon
    - else if <[time].hour> < 22:
        - define period Evening
    - define result "<[result]> <&e>🔔 <&f><[period]>"
    # map name
    - define location <script[timebar_worlds].data_key[<player.location.world.name>]>
    - define regions <player.location.regions.filter_tag[<[filter_value].id.starts_with[zone_]>]>
    - if <[regions].size> > 0:
        - define location <[regions].get[1].id.replace[zone_].with[].split[_].parse[to_sentence_case].space_separated>
    - define result "<[result]> <&c>📌 <&f><[location]>"
    # result
    - determine <[result]>

timebar_increment:
    debug: false
    type: task
    script:
    - define time <server.flag[timebar_time].if_null[<util.time_now>]>
    - define time <[time].add[5s]>
    - flag server timebar_time:<[time]>
    - run timebar_sync_sun

timebar_sync_sun:
    debug: false
    type: task
    script:
    - define time <server.flag[timebar_time].if_null[<util.time_now>]>
    - define thousanddivsixty <element[1000].div[60]>
    - define total_ticks <[time].hour.sub[6].mul[1000].add[<[time].minute.mul[<[thousanddivsixty]>]>].add[<[time].second.mul[<[thousanddivsixty].div[60]>]>].round_down.mod[24000]>
    - if <[total_ticks]> < 0:
        - define total_ticks <[total_ticks].add[24000]>
    - foreach <server.worlds.filter_tag[<[filter_value].name.ends_with[nether].not.and[<[filter_value].name.ends_with[the_end].not>]>]> as:world:
        - adjust <[world]> time:<[total_ticks].round_down.mod[24000]>

