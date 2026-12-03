#!/usr/bin/env zsh
dir=${1:?}
mkdir -p $dir
u=()
[[ -n ${UDID:-} ]] && u=(-u $UDID)
idevicecrashreport $u -e -k $dir || idevicecrashreport $u -n -e -k $dir || exit 1
files=($dir/Flasks-*.ips(N))
(( ${#files} )) || { echo "Отчётов Flasks нет" >&2; exit 1 }
print -r -- ${files[-1]}
head -50 ${files[-1]}
