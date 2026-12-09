#!/bin/bash

# Monitor names
INTERNAL_MONITOR="eDP-1"
EXTERNAL_MONITOR="HDMI-A-1"

adjust_monitors() {
    # Check if external monitor is connected
    if hyprctl monitors -j | jq -e ".[] | select(.name == \"$EXTERNAL_MONITOR\")" > /dev/null 2>&1; then
        # HDMI is connected - set laptop to 1.45 scale
        hyprctl keyword monitor "$INTERNAL_MONITOR,preferred,auto,1.6"
        hyprctl keyword monitor "$EXTERNAL_MONITOR,preferred,0x0,auto"
    else
        # HDMI not connected - set laptop to 1 scale
        hyprctl keyword monitor "$INTERNAL_MONITOR,preferred,auto,1"
    fi
}

# Run once on startup
adjust_monitors

# Listen for monitor events and adjust on changes
socat -U - UNIX-CONNECT:/tmp/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock | while read -r line; do
    if echo "$line" | grep -q "monitoradded\|monitorremoved"; then
        sleep 0.5  # Small delay to let monitor settle
        adjust_monitors
    fi
done
