# What is really stored, straight from each tool's database, as one JSON line.
. ~/b/lib.sh
case $1 in
plausible) j(){ ch "select toJSONString(map($1))"; }
 A=$(ch "select countIf(name='pageview'),uniqExactIf(user_id,name='pageview'),uniqExactIf(session_id,name='pageview'),countIf(name='Signup') from events_v2 format TSV")
 S=$(ch "select if(referrer_source='','direct',referrer_source),uniqExact(session_id) from events_v2 where name='pageview' group by 1 order by 1 format TSV"); P=$(ch "select pathname,count() from events_v2 where name='pageview' group by 1 order by 1 format TSV");;
umami) A=$(pg "select count(*) filter(where event_type=1),count(distinct session_id),count(distinct visit_id),count(*) filter(where event_name='Signup') from website_event" | tr '|' '\t')
 S=$(pg "select coalesce(nullif(utm_source,''),nullif(referrer_domain,''),'direct'),count(*) from (select distinct on(visit_id) * from website_event order by visit_id,created_at) x group by 1 order by 1" | tr '|' '\t'); P=$(pg "select url_path,count(*) from website_event where event_type=1 group by 1 order by 1" | tr '|' '\t');;
matomo) A=$(my "select (select count(*) from matomo_log_link_visit_action where idaction_event_category is null),count(distinct idvisitor),count(*),(select count(*) from matomo_log_link_visit_action where idaction_event_category is not null) from matomo_log_visit")
 S=$(my "select if(referer_name is null or referer_name='','direct',referer_name),count(*) from matomo_log_visit group by 1 order by 1"); P=$(my "select a.name,count(*) from matomo_log_link_visit_action l join matomo_log_action a on a.idaction=l.idaction_url where idaction_event_category is null group by 1 order by 1");;
esac
A="$A" S="$S" P="$P" python3 -c '
import os,json
d=lambda k:{l.split("\t")[0]:int(l.split("\t")[1]) for l in os.environ[k].splitlines()}
a=list(map(int,os.environ["A"].split()));print(json.dumps(dict(views=a[0],visitors=a[1],visits=a[2],signups=a[3],sources=d("S"),pages=d("P"))))'
