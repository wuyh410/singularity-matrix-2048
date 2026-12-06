// Rebuild the game soundtrack with Node, an installed GM DLS bank and FFmpeg.
// Usage: node tools/render_score.cjs <GM DLS file> <ffmpeg executable>
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { execFileSync } = require('node:child_process');
const [bankPath, encoder] = process.argv.slice(2);
if (!bankPath || !encoder) throw new Error('Expected a GM DLS bank and FFmpeg executable');
const bank = fs.readFileSync(bankPath);
const rate = 32000;
const root = path.resolve(__dirname, '..');

function chunks(parent) {
  const entries = [];
  for (let offset = parent.start + 4; offset + 8 <= parent.end;) {
    const length = bank.readUInt32LE(offset + 4);
    const start = offset + 8;
    entries.push({ id: bank.toString('ascii', offset, offset + 4),
      type: bank.toString('ascii', start, start + 4), start, end: start + length });
    offset = start + length + (length % 2);
  }
  return entries;
}
const find = (parent, id) => chunks(parent).find(c => c.id === id || c.type === id);
const file = { start: 8, end: bank.length };
const waves = chunks(find(file, 'wvpl'));
const voices = new Map();
for (const instrument of chunks(find(file, 'lins'))) {
  const header = find(instrument, 'insh').start;
  if (bank.readUInt32LE(header + 4) !== 0) continue;
  const program = bank.readUInt32LE(header + 8);
  const regions = chunks(find(instrument, 'lrgn')).map(region => {
    const keys = find(region, 'rgnh').start;
    const link = find(region, 'wlnk').start;
    const wave = waves[bank.readUInt32LE(link + 8)];
    const format = find(wave, 'fmt ').start;
    const sample = (find(region, 'wsmp') || find(wave, 'wsmp')).start;
    const data = find(wave, 'data');
    const loop = sample + bank.readUInt32LE(sample);
    return { low:bank.readUInt16LE(keys), high:bank.readUInt16LE(keys + 2),
      pitch:bank.readUInt16LE(sample + 4) - bank.readInt16LE(sample + 6) / 100,
      rate:bank.readUInt32LE(format + 4), start:data.start, length:(data.end - data.start) / 2,
      loopStart:bank.readUInt32LE(sample + 16) ? bank.readUInt32LE(loop + 8) : 0,
      loopLength:bank.readUInt32LE(sample + 16) ? bank.readUInt32LE(loop + 12) : 0 };
  });
  voices.set(program, regions);
}

// Each bar specifies note:onset:duration in quarter-note beats. The D–A–G–E
// contour reappears above different harmonies and rhythmic accompaniments.
const phrases = {
  lobby: [
    '74:0:1.5 76:2:0.5 81:2.75:1','79:0:1.25 76:1.5:0.5 74:2:1.6','72:0.5:1 74:1.5:0.5 77:2:1.6','76:0:2.5',
    '69:0.5:0.75 74:1.5:1 76:3:0.7','79:0:1.5 77:2:0.8 74:3:0.8','72:0:1 69:1.5:0.8 67:2.5:1','69:0:2.6',
    '77:0:1 81:1.5:0.5 84:2:1.5','83:0:0.8 81:1:1 79:2.5:1','77:0:1.5 74:2:0.5 72:3:0.8','76:0:2.6',
    '74:0:1 77:1.5:0.5 81:2:1.5','79:0:1 76:1:1 74:2:1.5','72:0:0.9 69:1:0.9 73:2.5:1','74:0:2.4'
  ],
  combat: [
    '74:0:0.7 74:1:0.4 77:1.5:0.4 81:2:1.25','79:0:0.7 76:1:0.7 74:2:0.45 72:3:0.8','77:0:1.2 79:1.5:0.4 81:2:0.8 84:3:0.75','83:0:1.5 79:2:1.3',
    '74:0:0.7 77:1:0.4 81:1.5:0.4 86:2:1.4','84:0:1 81:1.5:0.6 77:2.5:1','79:0:0.7 77:1:0.7 74:2:0.7 71:3:0.7','73:0:1.9 69:3:0.65',
    '81:0:1.3 84:1.5:0.45 86:2:1.5','84:0:0.9 81:1:0.9 79:2:1.45','77:0:0.7 74:1:0.7 77:2:0.45 81:2.5:1','79:0:2.8',
    '74:0:0.75 77:1:0.5 81:2:1.4','82:0:0.8 81:1:0.8 77:2:1.3','76:0:0.6 74:1:0.6 73:2:1.3','74:0:2.1 69:3.5:0.4'
  ],
  boss: [
    '62:0:1.6 69:2:1.3','68:0:1.3 65:2:1.4','67:0:1 70:1.5:0.6 74:2.5:1','73:0:2.7',
    '74:0:1.5 69:2:1.5','70:0:1.7 65:2:1.4','67:0:1 65:1:1 64:2:1.3','61:0:2.8',
    '74:0:1.2 77:1.5:0.5 81:2:1.5','80:0:1.7 77:2:1.3','79:0:1.3 82:1.5:0.7 86:2.5:1','85:0:2.6',
    '81:0:1.2 77:1.5:0.75 74:2.5:1','76:0:1.5 72:2:1.3','70:0:1 67:1:1 73:2:1.4','74:0:2.4'
  ],
  boss_p2: [
    '74:0:0.5 77:0.75:0.5 81:1.5:0.5 86:2:1.25','84:0:0.7 81:1:0.7 79:2:0.6 76:3:0.6','77:0:0.6 81:1:0.6 84:2:0.6 86:3:0.75','85:0:1.6 81:2:1.4',
    '86:0:0.9 84:1.5:0.4 81:2:1.3','82:0:1 77:1.5:0.6 74:2.5:1','79:0:0.45 77:0.75:0.45 76:1.5:0.45 73:2:1.4','74:0:2.7',
    '77:0:0.7 81:1:0.7 86:2:1.4','88:0:1.1 86:1.5:0.6 84:2.5:1','86:0:0.8 82:1:0.8 79:2:1.5','81:0:2.4 73:3:0.7',
    '74:0:0.5 77:0.75:0.5 81:1.5:0.5 86:2:1.5','84:0:0.7 81:1:0.7 77:2:1.4','79:0:0.6 76:1:0.6 73:2:1.3','74:0:2.25 69:3.5:0.4'
  ]
};
const chords = {
  D:[50,57,62,65,69], B:[46,53,58,62,65], F:[53,60,65,69,72], C:[48,55,60,64,67],
  G:[43,50,55,58,62], A:[45,52,57,61,64], E:[52,59,64,67,71], X:[49,56,61,65,68]
};
const arrangements = {
  lobby: [86,'D C F C D B G A F E B C D G A D',73],
  combat:[126,'D C F E D B G A F C B C D B A D',40],
  boss:[106,'D X G A D B G A D X G A D C G A',42],
  boss_p2:[148,'D C F A D B G D F C G A D B A D',40]
};
function render(mode, filename) {
  const [bpm, progression, lead] = arrangements[mode];
  const beat = 60 / bpm, frames = Math.round(64 * beat * rate);
  const left = new Float32Array(frames), right = new Float32Array(frames);
  function note(program, key, at, beats, volume, pan=0, attack=.014, release=.15, decay=0) {
    const w = voices.get(program).find(v => key >= v.low && key <= v.high);
    const step = w.rate / rate * 2 ** ((key - w.pitch) / 12);
    const sustain = beats * beat, start = Math.round(at * beat * rate);
    const length = Math.ceil((sustain + release) * rate);
    const l = volume * Math.sqrt((1-pan)/2), r = volume * Math.sqrt((1+pan)/2);
    let pos = 0;
    for (let i=0; i<length; i++,pos+=step) {
      const end = w.loopStart + w.loopLength;
      if (w.loopLength && pos >= end) pos = w.loopStart + (pos-end) % w.loopLength;
      const j = Math.floor(pos);
      if (j+1 >= w.length) break;
      const k = w.loopLength && j+1 === end ? w.loopStart : j+1;
      const a = bank.readInt16LE(w.start+j*2), b = bank.readInt16LE(w.start+k*2);
      const t=i/rate, gate=Math.min(1,t/attack) * Math.max(0,1-Math.max(0,t-sustain)/release)**2;
      const v=(a+(b-a)*(pos-j))/32768 * gate * Math.exp(-decay*t);
      const atFrame=(start+i)%frames;
      left[atFrame]+=v*l; right[atFrame]+=v*r;
    }
  }
  const quiet=mode==='lobby', climax=mode==='boss_p2', boss=mode==='boss';
  progression.split(' ').forEach((chord,bar)=>{
    const notes=chords[chord], at=bar*4;
    for(const token of phrases[mode][bar].split(' ')){
      const [pitch,on,duration]=token.split(':').map(Number);
      note(lead,pitch,at+on,duration,.78,-.08,quiet?.075:.035,.15);
      if (climax && bar>=8) note(73,pitch,at+on+.015,duration,.31,.25,.065,.16);
    }
    // Warm midrange strings leave the upper register open for the lead and merge bells.
    notes.slice(2,4).forEach((n,j)=>note(48,n-12,at+j*.02,3.65,quiet?.21:.26,j?.43:-.42,.16,.30));
    note(quiet?24:42,notes[0]-12,at,quiet?2.8:1.1,.72,-.12,.035,.16);
    if(!quiet) note(45,notes[1]-12,at+2,1.1,.62,.08,.014,.17);
    const rhythm=quiet?[0,1,1.5,2.5,3.25]:boss?[0,.75,1.5,2,2.75,3.5]:[0,.5,1,1.5,2,2.5,3,3.5];
    rhythm.forEach((on,j)=>{
      const n=notes[[1,2,3,4,2,3,1,4][(j+(bar%2)*2)%8]];
      note(quiet?46:107,n,at+on,.49,(j%3===0?.55:.36),-.4,.006,.22,quiet?1.4:2.1);
    });
    if(quiet){ if(bar%4===3) note(10,notes[4]+12,at+3,.45,.23,.52,.01,.46,2); return; }
    const drums=boss?[0,2.5]:climax?[0,.75,1.5,2,3,3.5]:[0,1.5,2.75];
    drums.forEach((on,j)=>note(116,j%2===0?49:56,at+on,.42,j===0?.78:.49,j%2?.26:-.24,.004,.18,4));
    if(bar%4===3) [3.25,3.5,3.75].forEach((on,j)=>note(116,59+j*2,at+on,.21,.33+j*.11,.22,.004,.08,6));
  });
  // Circular early reflections include the preceding bar on every loop.
  const dryL=left.slice(), dryR=right.slice();
  for(const [ms,gain] of [[53,.11],[89,.085],[151,.055],[229,.035]]){
    const d=Math.round(ms*rate/1000);
    for(let i=0;i<frames;i++){const j=(i+frames-d)%frames;left[i]+=dryR[j]*gain;right[i]+=dryL[j]*gain;}
  }
  let peak=0, power=0;
  for(let i=0;i<frames;i++){peak=Math.max(peak,Math.abs(left[i]),Math.abs(right[i]));power+=(left[i]**2+right[i]**2)/2;}
  const gain=Math.min(.85/peak,.14/Math.sqrt(power/frames));
  const wav=Buffer.alloc(44+frames*4);
  wav.write('RIFF');wav.writeUInt32LE(wav.length-8,4);wav.write('WAVEfmt ',8);wav.writeUInt32LE(16,16);
  wav.writeUInt16LE(1,20);wav.writeUInt16LE(2,22);wav.writeUInt32LE(rate,24);wav.writeUInt32LE(rate*4,28);
  wav.writeUInt16LE(4,32);wav.writeUInt16LE(16,34);wav.write('data',36);wav.writeUInt32LE(frames*4,40);
  for(let i=0;i<frames;i++){wav.writeInt16LE(Math.round(left[i]*gain*32767),44+i*4);wav.writeInt16LE(Math.round(right[i]*gain*32767),46+i*4);}
  fs.writeFileSync(filename,wav);
  console.log(mode,bpm+' bpm',(frames/rate).toFixed(2)+' s','peak dB', (20*Math.log10(peak*gain)).toFixed(1));
}
const temporary=fs.mkdtempSync(path.join(os.tmpdir(),'matrix-score-'));
try {
  for(const mode of Object.keys(phrases)){
    const wav=path.join(temporary,mode+'.wav');
    render(mode,wav);
    const dirs=['godot_project','h5_game'].map(p=>path.join(root,p,'assets','music'));
    dirs.forEach(d=>fs.mkdirSync(d,{recursive:true}));
    const output=path.join(dirs[0],mode+'.ogg');
    execFileSync(encoder,['-hide_banner','-loglevel','error','-y','-i',wav,'-c:a','libvorbis','-q:a','4',output]);
    fs.copyFileSync(output,path.join(dirs[1],mode+'.ogg'));
  }
} finally {
  for (const mode of Object.keys(phrases)) fs.rmSync(path.join(temporary, mode + '.wav'), { force: true });
  fs.rmdirSync(temporary);
}

