# Loads 1,000,000 identical views into each tool and saves the data as "big".
. ~/b/lib.sh; N=${2:-1000000}; W=${3:-big}
case $1 in
plausible) fresh plausible; python3 ~/b/dataset.py plausible $N; settled plausible; dc plausible stop plausible >/dev/null 2>&1; python3 ~/b/shift.py > /tmp/s.sql; dc plausible exec -T plausible_events_db clickhouse-client -d plausible_events_db --multiquery < /tmp/s.sql
 dc plausible exec -T plausible_db psql -U postgres -d plausible_db -c "update sites set stats_start_date=current_date-40, native_stats_start_at=now()-interval '40 days'"; ch "select toDate(timestamp),count(),uniq(user_id) from events_v2 where name='pageview' group by 1 order by 1 format TSV" | sed -n '1,2p;$p'; ch "select sum(sign),min(start),max(start),sum(sign*pageviews) from sessions_v2 format TSV"; up plausible;;
umami) fresh umami; python3 ~/b/dataset.py umami $N; settled umami; pg "select created_at::date,count(*),count(distinct session_id) from website_event group by 1 order by 1" | sed -n '1,2p;$p'; pg "vacuum analyze" ;;
matomo) fresh matomo; my "update matomo_site set ts_created=now()-interval 40 day"; dc matomo exec -T -u www-data app ./console cache:clear >/dev/null 2>&1
 dc matomo exec -T -u www-data app php < ~/b/ma_token.php > ~/b/t/ma.token
 python3 ~/b/dataset.py matomo $N; settled matomo; my "select date(visit_last_action_time),sum(visit_total_actions),count(*) from matomo_log_visit group by 1 order by 1" | sed -n '1,2p;$p'
 a=$(now); dc matomo exec -T -u www-data app ./console core:archive --force-idsites=1 > ~/b/r/archive-$W.log 2>&1; echo "{\"dataset\":\"$W\",\"views\":$N,\"archive_s\":$(since $a)}" | tee -a $R/6-archive.jsonl; tail -4 ~/b/r/archive-$W.log;;
esac; echo "$1 views $(views $1) disk $(disk $1) MB"; save $1 $W
