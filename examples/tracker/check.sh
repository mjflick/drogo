#!/bin/sh
# Serve the built tracker on a spare port with throwaway data and test it
# with curl: once on HTTP::Server, once under Cannoli when it is there.
#   CANNOLI=/path/to/cannoli CHECK_PORT=18090 ./check.sh
# BUILD=DIR tests the binaries of another build directory (examples/tracker-objects).
cd "$(dirname "$0")" || exit 1
CANNOLI=${CANNOLI:-$HOME/p/cannoli/cannoli}
PORT=${CHECK_PORT:-18090}
BUILD=${BUILD:-$PWD/build}
B=http://127.0.0.1:$PORT

n=0; failed=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); failed=$((failed+1)); echo "not ok $n - $1"; [ -n "$2" ] && echo "#   $2"; }
is()  { if [ "$1" = "$2" ]; then ok "$3"; else nok "$3" "got '$1', expected '$2'"; fi; }
has() { if printf '%s' "$1" | grep -q -- "$2"; then ok "$3"; else nok "$3" "no '$2' in: $(printf '%s' "$1" | head -c 300)"; fi; }
code() { curl -s -o /dev/null -w '%{http_code}' "$@"; }

wait_up() {
    i=0
    while [ $i -lt 50 ]; do
        curl -s -o /dev/null "$B/status/health" && return 0
        i=$((i+1)); sleep 0.1
    done
    return 1
}

run_checks() {   # $1 = label
    l=$1
    jar=$BUILD/check.cookies; rm -f $jar

    is "$(curl -s $B/status/health)" "ok 4 issues" "$l: Path action"
    has "$(curl -s $B/)" "<b>3</b> open, <b>1</b> closed" "$l: dashboard (Tracker)"
    is "$(curl -s -o /dev/null -w '%{http_code} %{redirect_url}' $B/issues)" "302 $B/issues/" "$l: auto_redirect"
    has "$(curl -s $B/issues/)" "CSV export should quote commas" "$l: list (Tracker::issues)"
    h=$(curl -s "$B/issues/?state=closed")
    has "$h" "Add a JSON API" "$l: closed issues listed"
    is "$(printf '%s' "$h" | grep -c 'Dark mode')" "0" "$l: open issues left out"
    has "$(curl -s $B/issues/1)" "Happens for me too" "$l: ActionRegex with a capture"
    is "$(code $B/issues/99)" "404" "$l: unknown issue"
    is "$(code $B/no/such/page)" "404" "$l: bad_dispatch"

    is "$(curl -s $B/issues/export/ | head -1 | tr -d '\r')" "id,title,state,author,opened,comments" "$l: CSV stream (Tracker::issues::export)"
    has "$(curl -s $B/issues/export/)" '^2,CSV export should quote commas,open,grace' "$l: inherited matching() feeds the export"
    has "$(curl -s "$B/issues/export/json?state=closed")" '"title":"Add a JSON API"' "$l: export as JSON"

    is "$(curl -s -o /dev/null -w '%{http_code} %{content_type}' $B/api/)" "200 application/json" "$l: API index, content type from the overridden init"
    has "$(curl -s $B/api/issues/)" '"count":4' "$l: API list (Tracker::api::issues)"
    has "$(curl -s $B/api/issues/2)" '"author":"grace"' "$l: API one issue"
    is "$(curl -s -w ' %{http_code}' $B/api/issues/77)" '{"error":"no issue 77"}
 404' "$l: API unknown issue"
    has "$(curl -s -w ' %{http_code}' $B/api/nothing/here | tr '\n' ' ')" 'no such endpoint.* 404' "$l: API catch-all, found on the walk back"
    has "$(curl -s -w ' %{http_code}' $B/api/issues/boom | tr '\n' ' ')" 'on purpose.* 500' "$l: API error handler (overridden)"
    is "$(code -d 'title=x' $B/api/issues/)" "401" "$l: API create needs a user"

    is "$(code $B/admin/)" "403" "$l: admin refused when signed out (mapping -> Tracker::Admin)"
    is "$(code -c $jar -d 'user=ada' $B/login)" "303" "$l: sign in"
    has "$(curl -s -b $jar $B/)" "signed in as <b>ada</b>" "$l: cookie read in init"
    is "$(code -b $jar $B/admin/)" "403" "$l: admin refused for ada"

    is "$(curl -s -b $jar -o /dev/null -w '%{http_code} %{redirect_url}' -d 'title=From+the+check&body=a%2Cb' $B/issues/create)" "303 $B/issues/5" "$l: create an issue"
    has "$(curl -s $B/issues/5)" "From the check" "$l: the new issue is stored"
    is "$(code -b $jar -d 'text=first' $B/issues/5/comment)" "303" "$l: comment"
    has "$(curl -s $B/issues/5)" "first" "$l: comment shown"
    is "$(code -b $jar -d '' $B/issues/5/close)" "303" "$l: close"
    has "$(curl -s $B/api/issues/5)" '"state":"closed"' "$l: state changed"
    has "$(curl -s -b $jar -d 'title=api+made' $B/api/issues/)" '"id":6' "$l: API create when signed in"

    is "$(code -c $jar -d 'user=admin' $B/login)" "303" "$l: sign in as admin"
    has "$(curl -s -b $jar $B/admin/)" "6 issues, 3 comments" "$l: admin page"
    has "$(curl -s -b $jar -w ' %{http_code}' $B/admin/boom | tr '\n' ' ')" 'on purpose.* 500' "$l: error handler (Tracker's)"
    is "$(code -b $jar -d '' $B/admin/reset)" "303" "$l: reset"
    has "$(curl -s $B/api/issues/)" '"count":4' "$l: sample data is back"
}

serve() {   # $1 = label, rest = command
    l=$1; shift
    rm -f $BUILD/check.json $BUILD/check.json.lock
    TRACKER_DATA=$BUILD/check.json "$@" >$BUILD/check.$l.log 2>&1 &
    pid=$!
    if wait_up; then
        run_checks "$l"
    else
        nok "$l: server did not start" "$(tail -3 $BUILD/check.$l.log)"
    fi
    kill $pid 2>/dev/null
    wait $pid 2>/dev/null
}

serve http-server $BUILD/tracker_http $PORT

if [ -x "$CANNOLI" ]; then
    serve cannoli "$CANNOLI" --library $BUILD/tracker.so --dev -h 127.0.0.1 -p $PORT
else
    echo "# no Cannoli at $CANNOLI: that half is skipped"
fi

echo "1..$n"
[ $failed -eq 0 ] && echo "# all checks passed" || echo "# $failed FAILED"
exit $failed
