// Keep all browser-specific pointer behavior outside the game simulation.
(() => {
  const mode = new URLSearchParams(location.search).get('mobile');
  if (mode !== '1' && (mode === '0' || !matchMedia('(pointer:coarse)').matches)) return;
  document.documentElement.classList.add('mobile');
  const canvas = document.querySelector('canvas');
  canvas.setAttribute('aria-label', 'Mosslight game with touch controls');
  const main = document.querySelector('main');
  const panel = document.createElement('aside');
  const bar = document.createElement('div');
  bar.id = 'bar';
  main.prepend(bar);
  main.append(panel);
  const inputs = [];
  const fingers = new Map();
  let stick, direction, state = {};
  const icons = {
    attack:'M4 20L18 6L20 4M8 16L5 13M8 16L11 19M11 10L18 3H21V6L14 13',
    jump:'M5 12L12 5L19 12M12 6V21M7 19H3M21 19H17',
    dash:'M6 5L13 12L6 19M13 5L20 12L13 19M2 12H6',
    bomb:'M11 6A8 8 0 1 0 18 10L20 7L16 3L13 6ZM16 4L19 2L22 4M6 13L9 10',
    hook:'M12 2V16M6 9H18M4 13V15A8 8 0 0 0 20 15V13M4 13L7 16M20 13L17 16',
    parry:'M4 6L12 3L20 6V12L18 16L12 21L6 16L4 12ZM12 7V16',
    door:'M5 20V4H18V20M3 21H21M13 12H15',
    cast:'M12 2L15 9L22 12L15 15L12 22L9 15L2 12L9 9ZM4 2V6M2 4H6',
    weapon:'M3 20L12 11M9 8L16 15M12 8L18 2H22V6L16 12M5 16L8 19',
    form:'M3 17L5 11L8 7H16L19 11L21 17L17 20H7ZM9 12V14M15 12V14M8 3H16',
    swap:'M3 8H20L15 3M21 16H4L9 21',
    forge:'M3 6L10 3L14 7L10 11ZM10 9L20 19M4 14L10 20M3 21H13',
    pause:'M8 5V19M16 5V19', skill:'M5 6L18 19M18 8V19H7M3 11L9 17',
    sound:'M3 10H6L11 5V19L6 14H3ZM15 9L17 12L15 15M19 5L22 12L19 19',
    muted:'M3 10H6L11 5V19L6 14H3ZM16 9L22 15M22 9L16 15',
  };
  const icon = name => '<svg aria-hidden="true" viewBox="0 0 24 24"><path d="' + icons[name] + '"/></svg>';
  const button = (key, text, style='', symbol='') =>
    '<button data-key="'+key+'" class="'+style+'">'+(symbol ? icon(symbol) : '')+'<span>'+text+'</span></button>';
  const primary = (key, text) => button(key,text,'primary');
  const back = button('back','Back');
  const control = (key, text) => button(key,text,'',key);

  function clear() {
    for (const target of fingers.values()) target.classList.remove('pressed');
    fingers.clear();
    if (stick) stick.firstElementChild.style.transform = '';
    direction = '';
    inputs.length = 0;
    inputs.push('clear');
  }

  function steer(e) {
    const rect = stick.getBoundingClientRect();
    const x = (e.clientX-rect.left)/rect.width*2-1;
    const y = (e.clientY-rect.top)/rect.height*2-1;
    const distance = Math.hypot(x,y);
    // Preserve radius and angle. The shared game code owns thresholds,
    // press edges and release timing on both the web and native phones.
    const next = '@'+Math.round(100*x)+','+Math.round(100*y);
    if (next !== direction) inputs.push(next);
    direction = next;
    const scale = 91/Math.max(1,distance);
    stick.firstElementChild.style.transform = 'translate('+x*scale+'%,'+y*scale+'%)';
  }

  // Action buttons fire on contact. Menu choices fire on release so a
  // cancelled gesture cannot spend parts or replace a checkpoint.
  main.addEventListener('pointerdown', e => {
    if (state.page === 'pause' && e.target === canvas && e.button === 0) {
      // Queue the tap with the menu inputs, even if it ends before the
      // next game tick. Use the live canvas bounds after a phone rotation.
      const rect = canvas.getBoundingClientRect();
      const x = (e.clientX - rect.left) / rect.width;
      const y = (e.clientY - rect.top) / rect.height;
      inputs.push('mix,' + x + ',' + y);
      e.preventDefault();
      return;
    }
    const target = e.target.closest('#stick,button[data-key]');
    if (!target || target.disabled || e.button !== 0) return;
    canvas.focus({preventScroll:true});
    e.preventDefault();
    if ([...fingers.values()].includes(target)) return;
    target.setPointerCapture(e.pointerId);
    fingers.set(e.pointerId,target);
    target.classList.add('pressed');
    if (state.page !== 'play') return;
    if (target === stick) steer(e);
    else inputs.push(target.dataset.key);
  });
  main.addEventListener('pointermove', e => {
    if (stick && fingers.get(e.pointerId) === stick) steer(e);
  });
  function release(e) {
    const target = fingers.get(e.pointerId);
    if (!target) return;
    fingers.delete(e.pointerId);
    target.classList.remove('pressed');
    if (state.page !== 'play') {
      if (e.type === 'pointerup' && target.contains(document.elementFromPoint(e.clientX,e.clientY))) {
        inputs.push(target.dataset.key);
      }
    } else if (target === stick) {
      direction = '';
      stick.firstElementChild.style.transform = '';
      inputs.push(e.type === 'pointerup' ? 'neutral' : 'cancel');
    } else inputs.push('-'+target.dataset.key);
  }
  for (const name of ['pointerup','pointercancel','lostpointercapture']) main.addEventListener(name,release);
  main.addEventListener('click', e => {
    const target = e.target.closest('button[data-key]');
    if (e.detail === 0 && target && state.page !== 'play') inputs.push(target.dataset.key);
  });
  main.addEventListener('contextmenu', e => e.preventDefault());
  function interrupt() {
    clear();
    if (state.page === 'play') inputs.push('pause');
  }
  window.addEventListener('blur',interrupt);
  document.addEventListener('visibilitychange', () => {if (document.hidden) interrupt()});
  matchMedia('(orientation:portrait)').addEventListener('change',interrupt);

  function menu(s) {
    switch(s.page) {
      case 'atlas': return '<div class="row">'+button('weapon','Zoom '+s.zoom)+
        primary('confirm',s.pin?'Unpin':'Pin')+button('form',s.count?'To pin':'Center')+'</div>'+
        '<div class="row">'+button('attack','Hints / '+s.hint)+back+'</div>';
      case 'pool': return s.entering ? '' : primary('confirm',s.ready?'Enter portal':'Skip awakening')+back;
      case 'opening': return primary('confirm','Skip intro');
      case 'home': return (s.save ? primary('row0','Continue')+'<small>'+s.save+'</small>'+button('row1','New run')
        : primary('row1','New run'))+'<div class="row">'+button('row2','Camp journal')+button('row3','Settings')+'</div>';
      case 'settings': {
        const settings = ['Sound','Icons','Shake','Basics','Minimap'].map((key,i) =>
          button('row'+i,key+' / '+s.values[i]));
        return '<div class="choices">'+settings.join('')+back+'</div>'+
          (s.paused ? '' : '<div class="row">'+button('row5','Export')+button('row6','Import')+'</div>');
      }
      case 'restore': return primary('row0','Cancel')+button('row1','Import save','danger');
      case 'difficulty': return '<b>Choose difficulty</b>'+
        button('row0','Easy<small>Keep progress and retry guardians freely</small>')+
        primary('row1','Normal<small>Restart the floor on death. One boss retry.</small>')+
        button('row2','Hard<small>One life for the entire run</small>')+back;
      case 'replace': return '<b>Replace your checkpoint?</b><small>'+s.save+'<br>Starting on '+s.difficulty+
        ' erases this save. Your journal stays.</small>'+primary('row0','Keep run')+button('row1','Replace and start','danger');
      case 'journal': return '<div class="row">'+button('weapon',['Lore','Runs','Bestiary','Recipes'][s.tab])+
        button('form',['Bestiary','Recipes','Lore','Runs'][s.tab])+'</div>'+
        (s.scroll ? '<div class="row">'+button('up','Previous')+button('down','Next')+'</div>' : '')+back;
      case 'pause': return '<div class="row">'+primary('pause','Resume')+button('settings','Settings')+'</div>'+
        '<div class="row">'+button('checkpoint','Checkpoint')+
        button('title','Title')+'</div><div class="row">'+button('fx',s.reduced?'Full FX':'Reduce FX')+
        (s.basics ? button('swap',s.basics) : '')+'</div>';
      case 'lost': return s.wait ? '' : (s.retry ? primary('confirm',s.retry) : '')+button('title','Title');
      case 'won': return primary('confirm','Keep forms and gear')+button('title','Title');
      case 'talk': return primary('confirm','Continue')+(s.ask ? button('form','Ask') : '')+back;
      case 'forge':
      case 'shop': {
        const items = s.items.map(([label,ready],i) => {
          const key = s.page==='shop' ? i+1 : i || 'weapon';
          return button(key,(i+1)+'  '+label,s.choice===i ? 'primary' : ready || s.page==='forge' ? '' : 'locked');
        });
        return '<div class="choices">'+items.join('')+'</div><div class="row">'+button('form',s.next)+(s.action ? primary('confirm',s.action) : '')+
          (s.reserve ? button('swap','To '+s.reserve) : '')+back+'</div>';
      }
    }
  }

  function render(json) {
    const s = JSON.parse(json);
    const change = state.page !== s.page;
    const updateBar = change || state.region !== s.region || state.muted !== s.muted;
    if (change || state.top !== s.top) clear();
    state = s;
    panel.dataset.page = s.page;
    if (updateBar) bar.innerHTML = s.region ? '<strong>'+s.region+'</strong>'+button('sound',s.muted?'Unmute':'Mute','symbol',s.muted?'muted':'sound')+
        (s.page==='play' ? button('pause','Pause','symbol','pause') : '') :
        '<strong>Mosslight</strong><a href="https://github.com/venetanji/mosslight/blob/main/docs/guide.md" target="_blank" rel="noopener">Field guide</a>';
    if (s.page !== 'play') {
      stick = null;
      const mapButton = s.page === 'pause' ? button('confirm','Map') : '';
      panel.innerHTML = '<div class="menu">'+menu(s)+mapButton+'</div>';
      panel.querySelectorAll('.locked').forEach(node => node.disabled=true);
      return;
    }
    // Keep captured buttons in place when a prompt, form or spell changes.
    if (change) {
      panel.innerHTML = '<div id="belt">'+control('forge','Forge')+control('weapon','Weapon')+
        control('form','Form')+control('swap','Swap')+control('skill','Dive')+'</div>'+
        '<div id="tip"></div><div id="deck"><div id="stick" role="group" aria-label="Move and aim"><i></i>'+
        '<div class="north">'+icon('jump')+'</div><div class="west">'+icon('dash')+'</div>'+
        '<div class="east">'+icon('dash')+'</div><div class="south">'+icon('jump')+'</div></div>'+
        '<div id="actions">'+control('door','Use')+control('cast','Cast')+
        control('dash','Dash')+control('parry','Parry')+control('jump','Jump')+control('attack','Strike')+'</div></div>';
      stick = panel.querySelector('#stick');
    }
    const key = name => panel.querySelector('[data-key="'+name+'"]');
    stick.dataset.view = s.top ? 'top' : 'side';
    stick.dataset.rim = s.rim;
    stick.setAttribute('aria-label', s.top ? 'Move, outer rim to dash' : 'Move, up to jump, sides to dash, down to aim');
    const tips = {move:'Slide gently to walk', jump:'Push to the top rim and hold to jump', attack:'Hold Strike to keep attacking',
      dash:'Push to the rim to dash', door:s.use==='Shift' ? 'Shift between views at the shrine' : 'Tap '+s.use+' to interact',
      parry:'Parry just before impact', form:'Change your form', skill:'Dive through the target'};
    if (s.boss) {
      tips.attack = 'Strike while the shield flashes';
      tips.dash = 'Dash clear of the attack';
      tips.jump = 'Jump over the shockwave';
    }
    const fallback = s.grove ? 'Move close to light up the action button' :
      (s.top ? 'Rim to dash  ·  Jump to hop' : '↑ Jump   ‹‹ Dash ››   ↓ Aim down');
    panel.querySelector('#tip').textContent = tips[s.hint] || fallback;
    key('skill').hidden = !s.dive;
    key('door').querySelector('span').textContent = s.use || 'Use';
    key('swap').hidden = s.hook;
    key('cast').querySelector('path').setAttribute('d', s.hook ? icons.hook : icons.cast);
    key('parry').querySelector('path').setAttribute('d', s.bomb ? icons.bomb : icons.parry);
    key('parry').querySelector('span').textContent = s.bomb ? 'Bomb' : 'Parry';
    key('cast').querySelector('span').textContent = s.locked ? 'LV3 Hook' : s.hook ? 'Grapple' : s.spell ? 'Cast '+s.spell : 'Cast';
    key('swap').querySelector('span').textContent = s.reserve ? 'Swap to '+s.reserve : 'Swap';
    for (const target of panel.querySelectorAll('.hint')) target.classList.remove('hint');
    stick.dataset.cue = s.hint || '';
    if (s.hint) (s.hint === 'move' ? stick : key(s.hint))?.classList.add('hint');
  }
  window.mosslightTouch = {render, drain:() => inputs.length ? inputs.splice(0).join(' ') : ''};
})();
