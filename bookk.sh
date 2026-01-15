#!/bin/bash

#set -u

export PATH=$(readlink $BASH_SOURCE):$PATH

index=ebook-meta-index.txt.zst
cache=/tmp/$index

debuglog() {
	echo "$(date +%F_%R) $@" >/dev/stderr
}
export -f debuglog

die() {
	echo $@
	exit 1
}

helpall() {
	argn=$(grep -P '^[\w\.]+\)' ${BASH_SOURCE[0]} | wc -l)
	helpn=$(grep -w ' -n "$help" ] && die ' ${BASH_SOURCE[0]} | grep -v helpn | wc -l)
	[ $argn -ne $helpn ] && echo incomplete help $helpn of $argn args && exit -1

	cat << EOF
bookk: Book keeping software

EOF

	# grep possible arguments from self
	cat ${BASH_SOURCE[0]} | grep -P '^[\w\.]+\)' | tr -d ')' |
		parallel --tag -k $0 help | qbtlib.sh table
	cat << EOF

examples:
	TODO
EOF
}


cmd=$1
shift
if [ "$cmd" = "help" ]; then
	help=1
	cmd=$1
	shift
fi

[ -z "$cmd" ] && helpall && die

case $cmd in
grep)
	[ -n "$help" ] && die 'grep while arguments exists'
	[ -s $index ] || die "error: no index file ($index)"
	[ -s $cache ] || pv $index -o $cache
	if [ -z "$1" ]; then
		zstdcat $cache
	else
		bash $0 grep ${@:2} | grep -i "$1" | cut -f1 | grep -F -f - <(zstdcat $cache)
	fi
	;;
find)
	[ -n "$help" ] && die 'find books'
	bash $0 grep "$@" | less
;;
getbook)
	[ -n "$help" ] && die 'zip book wwith sane filename'
	
	# author - title
	name=$(ebook-meta "$1" | grep -e ^Author -e ^Title | tac | cut -f2- -d: | sed 's/^\W*//' | sed -zE 's/[\n]/ - /g; s/ - $//')
	echo "$name"
	# append ext
	name="$name.${1##*.}.zip"
	
	zip "$name" "$1"
;;

syncdroid)
	[ -n "$help" ] && die 'sync books with adb'
	dir=${1:-.}
	( adb -d shell ls /mnt/shell/emulated/0/Books | dos2unix ; ls -1 "$dir" ) | sort | uniq -u | xargs -I '{}' adb -d push "$dir/"{} /mnt/shell/emulated/0/Books
;;

makeindex)
	[ -n "$help" ] && die 'generate txt file with all information about add books in dir'
	dir=${1:-.}
	set -e
	[ -s $index ] && echo $index exists, print yes to overwrite && read q

	[ $q = "yes" ] || exit -1

	find $dir -type f -iname '*.fb2' | parallel --tag --group --eta -j 200% ebook-meta |
		zstd --adapt > $index
;;

*)
	die no such command
	;;

esac

set +vx
