#!/bin/sh
# Mount both retained uppers as read-only lower layers for the stage build.
set -eu
runtime=$1 profile_upper=$2 integration_upper=$3 output=$4
shift 4
mkdir "$output/merged"
mount -t overlay overlay -o "ro,lowerdir=$profile_upper:$integration_upper:$runtime" "$output/merged"
cleanup() { status=$?; trap - EXIT; umount "$output/merged" || status=1; exit "$status"; }
trap cleanup EXIT
trap 'exit 128' HUP INT TERM
"$@"
