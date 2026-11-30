timebar_commands_add_time:
    debug: false
    type: command
    description: Adds time to the current timebar time.
    name: addtime
    usage: /addtime (time)
    permission: timebar.command.addtime
    tab completions:
        1: <list[1m|1h|1d]>
    script:
    - define input_time <context.args.get[1].if_null[null]>
    - if <[input_time]> == null:
        - narrate "<&c>Invalid time format. Please use a valid time format (e.g., 10s, 5m, 2h)."
        - stop
    - define duration <duration[<[input_time]>].if_null[null]>
    - if <[duration]> == null:
        - narrate "<&c>Invalid time format. Please use a valid time format (e.g., 10s, 5m, 2h)."
        - stop
    - define time <server.flag[timebar_time].if_null[<util.time_now>]>
    - define time <[time].add[<[input_time]>]>
    - flag server timebar_time:<[time]>
    - run timebar_sync_sun
