# Prints ClickHouse SQL that moves each loaded day window to its real date and spreads visits over the day.
import json,os
w=json.load(open(os.path.expanduser("~/b/t/windows.json")))
f=lambda c,ref:"multiIf("+",".join(f"{ref}<=toDateTime({e},'UTC'),toUInt32({d})" for d,b,e in w)+",toUInt32(0))"
for t,ref,cols in(("events_v2","timestamp",["timestamp"]),("sessions_v2","start",["start","timestamp"])):
    ex=lambda c:f"({c}-({f(c,ref)})*86400-toUInt32(toUnixTimestamp({ref})%86400)+3600+toUInt32(user_id%79200)) as {c}"
    print(f"create table tmp_{t} as {t};\ninsert into tmp_{t} select * replace({', '.join(ex(c) for c in cols)}) from {t} settings prefer_column_name_to_alias=1,max_partitions_per_insert_block=1000;\ntruncate table {t};\ninsert into {t} select * from tmp_{t} settings max_partitions_per_insert_block=1000;\ndrop table tmp_{t};")
