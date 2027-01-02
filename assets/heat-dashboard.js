(function(){var el=document.getElementById('heatDashboard');if(!el)return;var key='sb_publishable_4p80QT7444VeKUlp4ncNvg_OFa9ptaN';
function ptDate(d){return new Intl.DateTimeFormat('en-CA',{timeZone:'America/Los_Angeles'}).format(d);}
fetch('https://uwidjnnhdgtrpsymuhwp.supabase.co/rest/v1/v_heat_public_209?select=pt_date,lane_key,permalink,basis,posted_at,pt_hour,is_facebook&order=posted_at.desc&limit=3000',{headers:{apikey:key,Authorization:'Bearer '+key,'Accept-Profile':'public'},cache:'no-store'})
.then(function(r){if(!r.ok)throw Error(r.status);return r.json();})
.then(function(rows){var today=ptDate(new Date());var t=rows.filter(function(x){return x.pt_date===today;});
var fb=t.filter(function(x){return x.is_facebook;});var hours=Array(24).fill(0),unknown=0;
t.forEach(function(x){if(x.pt_hour===null||x.pt_hour===undefined)unknown++;else hours[x.pt_hour]++;});
var week={};rows.forEach(function(x){week[x.pt_date]=(week[x.pt_date]||0)+1;});
var lanes={};fb.forEach(function(x){lanes[x.lane_key]=(lanes[x.lane_key]||0)+1;});
var stale=t.length?'':' STALE basis unknown';
el.innerHTML='<h2>🔥 Heat Map today '+t.length+'/888 gap '+(888-t.length)+stale+'</h2>'
+'<p>Facebook today '+fb.length+' · '+Object.keys(lanes).sort().map(function(k){return k+' '+lanes[k];}).join(' · ')+'</p>'
+'<p>Hourly PT '+hours.map(function(v,h){return h+':'+v;}).join(' ')+' · hour basis unknown '+unknown+'</p>'
+'<p>Last week separate '+Object.keys(week).sort().reverse().map(function(d){return d+' '+week[d];}).join(' · ')+'</p>'
+'<p>Floor not census · source v_heat_posts_joined_209 · read '+new Date().toLocaleString('en-US',{timeZone:'America/Los_Angeles'})+' PT</p>'
+'<p>'+t.slice(0,8).map(function(x){return '<a href="'+x.permalink+'">'+x.lane_key+'</a>';}).join(' · ')+'</p>';})
.catch(function(e){el.innerHTML='<h2>🔥 Heat Map</h2><p>Public feed unavailable basis unknown. Exact blocker '+e.message+'</p>';});})();
