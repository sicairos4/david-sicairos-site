
// v3 filters, search, youtube facade, reader progress. No tracking.
(function(){
 var chips=document.querySelectorAll('.chip[data-filter]');
 function apply(f,q){document.querySelectorAll('.asset').forEach(function(c){
   var ok=(f==='all'||c.dataset.platform===f||c.dataset.type===f);
   if(q&&c.textContent.toLowerCase().indexOf(q)<0)ok=false;
   c.hidden=!ok;});}
 chips.forEach(function(ch){ch.addEventListener('click',function(){
   chips.forEach(function(x){x.classList.remove('on')});ch.classList.add('on');
   var s=document.getElementById('assetSearch');
   apply(ch.dataset.filter,s?s.value.toLowerCase():'');});});
 var s=document.getElementById('assetSearch');
 if(s)s.addEventListener('input',function(){
   var on=document.querySelector('.chip.on');
   apply(on?on.dataset.filter:'all',s.value.toLowerCase());});
 document.querySelectorAll('.facade[data-yt]').forEach(function(b){
   b.addEventListener('click',function(){
     var f=document.createElement('iframe');
     f.src='https://www.youtube-nocookie.com/embed/'+b.dataset.yt+'?autoplay=1&rel=0';
     f.title='Video player';f.allow='autoplay; encrypted-media; picture-in-picture';
     f.allowFullscreen=true;f.referrerPolicy='strict-origin-when-cross-origin';
     b.replaceChildren(f);b.removeAttribute('data-yt');});});
 var bar=document.getElementById('readProgress');
 if(bar)addEventListener('scroll',function(){
   var h=document.documentElement;
   bar.style.width=(h.scrollTop/(h.scrollHeight-h.clientHeight)*100)+'%';},{passive:true});
})();
