#
# Text Utilities used in many places where text happens (chat, commands, inputs, etc...)
#

# Removes chars past \u9000 from the message as these are used in the resource pack.
text_remove_forbidden_chars:
    debug: false
    type: procedure
    definitions: input
    script:
    - determine <[input].replace_text[regex:[\u9000-\uFFFF]].with[]>
