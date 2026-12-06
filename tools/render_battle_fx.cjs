// Both clients sample these transparent animation sheets at 32 frames per second.
const fs = require('node:fs');
const path = require('node:path');
const size = 112;
const ink = '#332437', light = '#fff8dc', gold = '#ffd881';
function polygon(points, fill, edge = false) {
  return '<polygon points="' + points + '" fill="' + fill + '"' +
    (edge ? ' stroke="' + ink + '" stroke-width="1.35" stroke-linejoin="round"' : '') + '/>';
}
function rotate(angle, body) { return '<g transform="rotate(' + angle + ')">' + body + '</g>'; }
function nib(angle, r, length, width, color) {
  return rotate(angle, polygon([[r,0],[r+length*.47,-width],[r+length,0],[r+length*.30,width*.55]].join(' '), color, true));
}
function flare(t, color, rays, radius) {
  return Array.from({length:rays}, (_,i) => nib(i*360/rays-19, radius+t*15,
    (i%2 ? 13 : 24)*(1-t)+2, 3.5*(1-t)+.3, i%3 ? color : light)).join('');
}
function merge(t, color) {
  return flare(t,color,8,14) + rotate(-22,polygon('-18,2 -6,-1 -2,-12 1,-3 17,-6 5,1 0,10 -2,4',light,true));
}
function latch(t) {
  const r=12+17*t;
  let out='';
  for (let i=0;i<4;i++) out+=rotate(45+90*i,polygon([[r,-9],[r+5,-13],[r+5,3],[r-7,9],[r-7,5],[r,1]].join(' '),gold,true));
  if(t>.16)out+=rotate(-37,polygon('-39,2 -8,-2 35,-1 2,2 -28,4',light,true));
  return out;
}
function phase(t, mirror) {
  const beat=t/.405;
  let body='';
  if(mirror) {
    for(let i=0;i<7;i++){
      const r=14+Math.max(0,beat-1)*10+(i%3)*3;
      const shard=polygon([[r,-2],[r+11,-10],[r+7,3],[r-3,8]].join(' '),i%2?'#c9a6e3':'#99dedf',true);
      body+=rotate(i*51+8*t,shard);
    }
    for(let i=0;i<3;i++) if(t>=[0,.10,.20][i] && beat<1.25)
      body+=rotate(38+114*i,'<path d="M-8 3 L4 -2 L12 0 L27 -9 L23 -5 L43 -14" fill="none" stroke="'+light+'" stroke-width="2"/>');
  } else {
    for(let i=0;i<2;i++)body+=rotate(-35+80*i+35*t,'<ellipse rx="'+(43-Math.min(1,beat)*12)+'" ry="12" fill="none" stroke="'+(i?gold:'#aa91d9')+'" stroke-width="2.3" stroke-dasharray="113 11 29 26"/>');
    body+=flare(Math.max(0,1-Math.min(1,beat)),'#b79fe8',6,6);
  }
  if(t>=.405) body+=flare(Math.min(1,(t-.405)/.55),gold,9,14);
  return body;
}
function ward(t, broken = false) {
  const teal = '#7de6d6';
  const shield = '<path d="M0 -32 L26 -20 L23 1 Q18 20 0 31 Q-18 20 -23 1 L-26 -20 Z" fill="#236b7c" fill-opacity=".64" stroke="' + light + '" stroke-width="2.5"/>';
  const inner = '<path d="M-19 -15 L0 -23 L19 -15 M-15 4 L0 21 L15 4" fill="none" stroke="' + teal + '" stroke-width="3"/>';
  const crack = broken ? '<path d="M5 -28 L-6 -8 L2 -6 L-7 7 L2 6 L-5 26" fill="none" stroke="#ff997d" stroke-width="4"/>' : '';
  return '<g transform="scale(' + (.80+.23*Math.sin(t*Math.PI)) + ')">' + shield + inner + crack + '</g>' + flare(t, broken ? '#ffaa82' : teal, 6, 27);
}
function slash(t) {
  const reach = 1 - .35 * t;
  return flare(t,'#ff9c72',7,13) + rotate(-37,'<g transform="scale(' + reach + ')">' +
    polygon('-49,5 -18,-1 -25,-5 8,-4 47,-9 20,0 27,1 -6,6 2,2', '#ff794f', true) +
    polygon('-38,3 5,-2 39,-7 8,0 -3,2', light) + '</g>');
}
function nova(t, blue) {
  const color = blue ? '#88e5df' : '#ff945e';
  if (t < 4/23) {
    const k = t * 23/4;
    return Array.from({length:8},(_,i)=>nib(i*45+10,29-23*k,12,2,color)).join('');
  }
  const p = (t*23-4)/19;
  if (blue) return ward(p) + rotate(25*p,'<ellipse rx="' + (20+28*p) + '" ry="' + (9+17*p) + '" fill="none" stroke="#caf8eb" stroke-width="2"/>');
  return flare(p,color,12,8) + rotate(-19,polygon('-42,1 -7,-4 0,-22 5,-5 43,-2 7,4 0,23 -4,5',light,true));
}
const specs = {
  strike:[8,slash], guard:[8,t=>ward(t)], fracture:[8,t=>ward(t,true)],
  charge:[8,t=>rotate(-12,'<ellipse rx="'+(10+22*t)+'" ry="'+(5+11*t)+'" fill="none" stroke="#9ff5e7" stroke-width="3"/>') + nib(-90,4+10*t,9,3,light)],
  nova_red:[24,t=>nova(t,false)], nova_blue:[24,t=>nova(t,true)],

  red: [8,t=>merge(t,'#fb846e')], blue:[8,t=>merge(t,'#81e6d7')], pure:[8,t=>merge(t,gold)],
  latch:[8,latch], impact:[8,t=>flare(t,gold,11,5)],
  mirror:[32,t=>phase(t*31/32,true)], gravity:[32,t=>phase(t*31/32,false)]
};
for(const [name,[count,paint]] of Object.entries(specs)) {
  let body='';
  for(let frame=0;frame<count;frame++){
    const t=frame/(count-1), fade=Math.min(1,(1-t)*3.7);
    body+='<g transform="translate('+((frame%8+.5)*size)+' '+((Math.floor(frame/8)+.5)*size)+')" opacity="'+fade.toFixed(3)+'">'+paint(t)+'</g>';
  }
  const svg='<svg xmlns="http://www.w3.org/2000/svg" width="'+(size*8)+'" height="'+(size*count/8)+'">'+body+'</svg>';
  for(const project of ['h5_game','godot_project']){
    const dir=path.resolve(__dirname,'..',project,'assets','battle_fx');
    fs.mkdirSync(dir,{recursive:true});fs.writeFileSync(path.join(dir,name+'.svg'),svg);
  }
}
