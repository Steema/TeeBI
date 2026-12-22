'use strict';
const $=id=>document.getElementById(id);
const fmt=n=>n==null?'—':n.toLocaleString('ca-ES');
const label={base:'Original',repeat:'Repetició',off:'False',on:'True',explicit:'Colors explícits',multi:'Dues · False',multiOn:'Dues · True',theme:'Tema Flat',themeOff:'Flat · False',themeOn:'Flat · True',convert:'Origen True',fromOff:'Origen False',palette:'Paleta',range:'Rang',plain:'Sense rang ni paleta',depth:'Vista 3D'};
const pairs=[
 ['ColorEachPoint','off','on','px'],['Dues sèries','multi','multiOn','multi'],
 ['TFlatTheme','themeOff','themeOn','theme'],['Canvi de tipus','fromOff','convert','source'],
 ['Color explícit','on','explicit'],['Tema i original','base','theme'],['Paleta i rang','palette','range'],
 ['Paleta i índex','palette','plain'],['Profunditat','base','depth'],['Control','base','repeat','noise'],
 ['VCL i FMX · True','on','on'],['VCL i FMX · False','off','off'],['Tots els assajos']];
let list=[],current=0,matrix=false;
const platform=()=>$('platform').value;
const name=x=>x.name.slice(1).replace(/Series$/,'');
const result=r=>r.px==null?'No disponible':r.noise!==0?'Variable':r.px?'Canvia':'Idèntic';
const themeEffect=r=>r.px!=null&&r.theme!=null&&Boolean(r.px)!==Boolean(r.theme);
const resets=r=>Object.values(r.rows).some(v=>Array.isArray(v)&&v[1]!==v[2]);
const issue=r=>Object.values(r.rows).some(v=>typeof v==='string');
const status=r=>'<span class="tag '+(r.px===null||r.noise?'warn':r.px?'change':'')+'">'+result(r)+(r.px?' · '+fmt(r.px)+' px':'')+'</span>';
const escapeText=t=>String(t).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;');
function picture(r,key,full=false,extra=''){
 const values=r.rows[key],f=r.stem.slice(0,3);
 const caption='<figcaption>'+extra+label[key]+'</figcaption>';
 if(!Array.isArray(values))return '<figure>'+caption+'<div class="empty">'+escapeText(values|| (r.status==='unavailable'?'Sense unitat en aquesta compilació':'No aplicable'))+'</div></figure>';
 const [init,before,after,points,series,flags,colors]=values;
 const chips=colors.split(' ').filter(Boolean).map(c=>{
  const hex=f==='VCL'?c.slice(6)+c.slice(4,6)+c.slice(2,4):c.slice(2);
  return '<i class="swatch" title="ValueColor $'+c+'" style="background:#'+hex+'"></i>';
 }).join('');
 const facts=full?'<small>'+points+' punts · '+series+' sèries · ColorEachPoint '+init+' → '+before+' → '+after+(flags==='-'?'':' · Rang '+flags[0]+' · Paleta '+flags[1])+'</small>':'';
 return '<figure>'+caption+'<img loading="lazy" src="images/'+r.stem+key+'.png" alt="'+r.stem+key+'"><div class="swatches">'+chips+'</div>'+facts+'</figure>';
}
for(const g of [...new Set(data.map(x=>x.group))].sort())$('family').add(new Option(g,g));
pairs.forEach(([title],i)=>$('mode').add(new Option(title,i)));
function render(){
 const f=platform(),q=$('query').value.toLowerCase().trim(),g=$('family').value,t=$('filter').value;
 const all=data.map(x=>x[f]);
 $('stats').innerHTML=['Canvia','Idèntic','Variable','No disponible'].map(k=>[k,all.filter(r=>result(r)===k).length]).filter(([,n])=>n).map(([k,n])=>'<span><b>'+n+'</b>'+k+'</span>').join('');
 list=data.filter(x=>(!g||x.group===g)&&x.name.toLowerCase().includes(q)&&(!t||(t==='Incidències'?issue(x[f]):t==='Depèn del tema'?themeEffect(x[f]):t==='Modifica la propietat'?resets(x[f]):result(x[f])===t)));
 list.sort((a,b)=>{const s=$('sort').selectedIndex;return (s===1?((b[f].px??-1)-(a[f].px??-1)):s===2?a.group.localeCompare(b.group):0)||a.name.localeCompare(b.name)});
 $('info').textContent=list.length+' de 91 · '+(matrix?'Píxels diferents per parella. Selecciona una fila per obrir la fitxa.':'Selecciona una sèrie per veure tots els assajos.');
 $('toggle').setAttribute('aria-pressed',String(matrix));
 $('cards').hidden=matrix;$('matrix').hidden=!matrix;
 $('cards').innerHTML=matrix?'':list.map((x,i)=>{
  const r=x[f];
  return '<article tabindex="0" role="button" data-i="'+i+'"><div class="line"><h3>'+name(x)+'</h3>'+status(r)+'</div><small>'+x.group+' · '+f+(issue(r)?' · '+'Incidència':'')+'</small><div class="pair">'+picture(r,'off')+picture(r,'on')+'</div></article>';
 }).join('');
 $('matrix').innerHTML=!matrix?'':'<table><thead><tr><th>Sèrie</th><th>Inicial</th><th>Una sèrie</th><th>Dues</th><th>Flat</th><th>Conversió</th><th>Control</th><th>Estat</th></tr></thead><tbody>'+list.map((x,i)=>{
  const r=x[f];
  return '<tr data-i="'+i+'" tabindex="0"><td>'+name(x)+(issue(r)?' ⚠':'')+'</td><td>'+(r.rows.base?.[0]??'—')+'</td>'+['px','multi','theme','source','noise'].map(k=>'<td>'+fmt(r[k])+'</td>').join('')+'<td>'+status(r)+'</td></tr>';
 }).join('')+'</tbody></table>';
}
function show(i){
 current=(i+list.length)%list.length;
 const x=list[current],f=platform(),r=x[f],m=$('mode').selectedIndex;
 $('title').textContent=x.name+' · '+f;
 const [title,a,b,metric]=pairs[m],cross=m===10||m===11;
 $('compare').innerHTML=!a?Object.keys(label).filter(k=>r.rows[k]).map(k=>picture(r,k,true)).join('')||'No disponible':cross?picture(x.VCL,a,true,'VCL · ')+picture(x.FMX,b,true,'FMX · '):picture(r,a,true)+picture(r,b,true);
 const warnings=[];
 if(x.id==='gisraster')warnings.push('Tessel·les sintètiques locals, sense dades de mapa externes.');
 if(resets(r))warnings.push('La sèrie modifica ColorEachPoint en dibuixar en algun dels assajos.');
 if(themeEffect(r))warnings.push('El tema Flat canvia el resultat de la comparació.');
 $('notes').innerHTML=warnings.map(w=>'<p class="tag warn">'+w+'</p>').join('');
 $('summary').innerHTML='<p>'+(metric&&r[metric]!=null?'<b>'+fmt(r[metric])+' píxels diferents</b> · ':'')+'<small>ColorEachPoint al constructor → abans de dibuixar → després de dibuixar. Les mostres corresponen als primers 12 valors com a màxim.</small></p>';
 if(!$('detail').open)$('detail').showModal();
 $('detail').scrollTop=0;
}
for(const id of ['platform','filter','family','sort','query'])$(id).oninput=render;
$('toggle').onclick=()=>{matrix=!matrix;render()};
for(const id of ['cards','matrix']){
 $(id).onclick=e=>{const el=e.target.closest('[data-i]');if(el){$('mode').selectedIndex=$('filter').value==='Depèn del tema'?2:0;show(Number(el.dataset.i))}};
 $(id).onkeydown=e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();e.target.click()}};
}
$('close').onclick=()=>$('detail').close();
$('prev').onclick=()=>show(current-1);
$('next').onclick=()=>show(current+1);
$('mode').onchange=()=>show(current);
$('compare').onclick=e=>{if(e.target.tagName==='IMG')e.target.parentElement.classList.toggle('large')};
$('detail').onkeydown=e=>{if(e.target.tagName!=='SELECT'&&['ArrowLeft','ArrowRight'].includes(e.key))show(current+(e.key==='ArrowLeft'?-1:1))};
render();
