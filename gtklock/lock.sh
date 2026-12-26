#!/usr/bin/env bash

exec gtklock \
    --style "$HOME/.config/gtklock/style.css" \
    --background "$HOME/.config/sway/screen-lock.png" \
    "$@"
