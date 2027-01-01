user=$1
bus="unix:path=/run/user/$(id -u "$user")/bus"
container=(-P /var/lib/waydroid/lxc -n waydroid)
feedback=org.sigxcpu.Feedback
object=/org/sigxcpu/Feedback

android() {
    timeout --kill-after=1s 5s lxc-attach -l ERROR "${container[@]}" --clear-env \
        --set-var ANDROID_ROOT=/system --set-var ANDROID_DATA=/data \
        --set-var PATH=/system/bin -- "$@"
}

sync_profile() {
    # Never thaw or start Android just to change its ringer. A RUNNING
    # transition after startup/resume will retry the current host profile.
    while true; do
        if [[ $(lxc-info "${container[@]}" -sH) != RUNNING ]]; then
            return 0
        fi
        if [[ $(android /system/bin/getprop sys.boot_completed 2>/dev/null) == 1 ]]; then
            break
        fi
        sleep 2
    done

    local profile mode result actual
    profile=$(runuser -u "$user" -- busctl --address="$bus" get-property "$feedback" "$object" "$feedback" Profile) || return 1
    case "$profile" in
        's "full"') mode=2 ;;
        's "quiet"') mode=1 ;;
        's "silent"') mode=0 ;;
        *) return 0 ;;
    esac

    # Android 13 / LineageOS 20 lacks the ringer-mode shell command.
    # Transactions 39 (setRingerModeExternal) and 41 (getRingerModeExternal)
    # were verified in the framework.jar of the pinned Waydroid image.
    if [[ $(android /system/bin/getprop ro.build.version.sdk) != 33 ]]; then
        echo "Unsupported Android SDK for ringer mode synchronization" >&2
        return 1
    fi
    result=$(android /system/bin/service call audio 39 i32 "$mode" s16 android) || return 1
    if [[ ! $result =~ Parcel\(00000000 ]]; then
        echo "Android rejected ringer mode $mode: $result" >&2
        return 1
    fi
    result=$(android /system/bin/service call audio 41) || return 1
    if [[ ! $result =~ Parcel\(00000000[[:space:]]+0000000([012]) ]]; then
        echo "Could not read Android ringer mode: $result" >&2
        return 1
    fi
    actual=${BASH_REMATCH[1]}
    # Android maps vibrate to silent on devices without a vibrator HAL.
    if [[ $actual != "$mode" && ! ( $mode == 1 && $actual == 0 ) ]]; then
        echo "Android ringer mode $actual did not match $mode" >&2
        return 1
    fi
    echo "Feedbackd $profile -> Android ringer mode $actual"
}

# Both listeners are event-driven. In particular, changing the alert slider
# while Android is frozen is applied when it next resumes.
{
    runuser -u "$user" -- stdbuf -oL gdbus monitor --address "$bus" \
        --dest "$feedback" --object-path "$object" &
    feedback_monitor=$!
    stdbuf -oL lxc-monitor "${container[@]}" &
    container_monitor=$!
    trap 'kill "$feedback_monitor" "$container_monitor" 2>/dev/null || true' EXIT
    printf '%s\n' initial
    wait -n "$feedback_monitor" "$container_monitor"
    exit 1
} | while IFS= read -r event; do
    case "$event" in
        initial|*"'Profile'"*|*"is owned by"*|*"[RUNNING]"*) sync_profile || true ;;
    esac
done
