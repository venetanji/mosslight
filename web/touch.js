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
  let icons;
  const icon = name => '<i class="emblem" aria-hidden="true" style="--tile:'+icons[name]+'"></i>';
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
    // Both sprites share a pixel grid. Travel 58% of the pad radius.
    const scale = 29/Math.max(1,distance);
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
      case 'home': return (s.save ? primary('row0','Continue<small>'+s.save+'</small>')+button('row1','New run')
        : primary('row1','New run'))+button('row2','Camp journal')+button('row3','Settings');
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
      case 'pause': return '<div class="row">'+primary('pause','Resume')+button('confirm','Map')+'</div>'+
        '<div class="row">'+button('settings','Settings')+button('fx',s.reduced?'Full FX':'Reduce FX')+'</div>'+
        '<div class="row">'+button('checkpoint','Checkpoint')+button('title','Title')+'</div>'+
        (s.basics ? button('swap',s.basics) : '');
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

  function resizeField() {
    const full = state.page === 'play' || state.page === 'atlas';
    const ratio = main.clientWidth/Math.max(main.clientHeight,1);
    const width = full && ratio>1 ? Math.round(408*ratio) : 400;
    const height = full ? Math.round(width/ratio) : 360;
    const bridge = window.mosslightTouch;
    if (bridge.width===width && bridge.height===height) return;
    bridge.width=width;
    bridge.height=height;
    canvas.width=width*2;
    canvas.height=height*2;
  }
  function render(json) {
    const s = JSON.parse(json);
    const change = state.page !== s.page;
    const updateBar = change || state.region !== s.region || state.muted !== s.muted;
    if (change || state.top !== s.top) clear();
    state = s;
    main.dataset.scene = panel.dataset.page = s.page;
    main.classList.toggle("title-board", !s.region);
    if (change) resizeField();
    if (updateBar) bar.innerHTML = s.page==='play' ?
        button('atlas','Map','symbol','atlas')+button('pause','Pause','symbol','pause') :
        s.region ? '<strong>'+s.region+'</strong>'+button('sound',s.muted?'Unmute':'Mute','symbol',s.muted?'muted':'sound') :
        '<a href="https://github.com/venetanji/mosslight/blob/main/docs/guide.md" target="_blank" rel="noopener">Field guide</a>';
    if (s.page !== 'play') {
      stick = null;
      panel.innerHTML = '<div class="menu">'+menu(s)+'</div>';
      panel.querySelectorAll('.locked').forEach(node => node.disabled=true);
      return;
    }
    // Keep captured buttons in place when a prompt, form or spell changes.
    if (change) {
      panel.innerHTML = '<div id="belt">'+control('weapon','Weapon')+
        control('form','Form')+control('swap','Swap')+control('skill','Dive')+control('forge','Forge')+'</div>'+
        '<div id="tip"></div><div id="deck"><div id="stick" role="group" aria-label="Move and aim"><i></i>'+
        '</div>'+
        '<div id="actions">'+control('door','Use')+control('cast','Cast')+
        control('parry','Parry')+control('jump','Jump')+control('attack','Strike')+'</div></div>';
      stick = panel.querySelector('#stick');
      const count = document.createElement('b');
      count.setAttribute('aria-hidden','true');
      panel.querySelector('[data-key=cast]').append(count);
    }
    const key = name => panel.querySelector('[data-key="'+name+'"]');
    stick.dataset.view = s.top ? 'top' : 'side';
    stick.dataset.rim = s.rim;
    stick.dataset.shaft = s.shaft;
    stick.setAttribute('aria-label', s.top ? 'Move, outer rim to dash' : 'Move, up to jump, sides to dash, down to aim');
    const tips = {move:'Slide gently to walk', jump:'Push to the top rim and hold to jump', attack:'Hold Strike to keep attacking',
      dash:'Push to the rim to dash', door:s.use==='Shift' ? 'Shift between views at the shrine' : 'Tap '+s.use+' to interact',
      parry:'Parry just before impact', form:'Change your form', skill:'Dive through the target'};
    if (s.boss) {
      tips.attack = 'Strike while the shield flashes';
      tips.dash = 'Dash clear of the attack';
      tips.jump = 'Jump over the shockwave';
    }
    const fallback = s.shaft ? 'Roll across the top to kick off a wall' : s.grove ? 'Move close to light up the action button' :
      (s.top ? 'Rim to dash  ·  Jump to hop' : 'Flick ↖ or ↗ for a dash jump');
    panel.querySelector('#tip').textContent = tips[s.hint] || fallback;
    key('skill').hidden = !s.dive;
    key('forge').hidden = !s.forge;
    key('swap').hidden = s.hook;
    key('swap').disabled = !s.reserve;
    // Keep the names available to screen readers while displaying just the art.
    key('door').querySelector('span').textContent = s.use || 'Use';
    key('jump').querySelector('span').textContent = s.top ? 'Hop' : 'Jump';
    const cast = key('cast');
    cast.disabled = s.casts === 0;
    cast.classList.toggle('locked-hook',s.locked);
    cast.querySelector('.emblem').style.setProperty('--tile',icons[s.cast_icon]);
    cast.querySelector('b').hidden = s.hook;
    cast.querySelector('b').textContent = s.hook ? '' : s.casts;
    cast.querySelector('span').textContent = s.hook ? (s.locked ? 'Grapple at level 3' : 'Grapple') :
      s.casts ? 'Cast '+s.spell+', '+s.casts+' remaining' : 'No spells';
    key('parry').querySelector('.emblem').style.setProperty('--tile',s.bomb ? icons.bomb : icons.parry);
    key('parry').querySelector('span').textContent = s.bomb ? 'Bomb' : 'Parry';
    key('swap').querySelector('span').textContent = s.reserve ? 'Swap to '+s.reserve : 'Swap';
    for (const target of panel.querySelectorAll('.hint')) target.classList.remove('hint');
    stick.dataset.cue = s.hint || '';
    if (s.hint) (['move','dash'].includes(s.hint) ? stick : key(s.hint))?.classList.add('hint');
  }
  window.mosslightTouch = {width:400, height:360, symbols:json => icons=JSON.parse(json), render, drain:() => inputs.length ? inputs.splice(0).join(' ') : ''};
  new ResizeObserver(resizeField).observe(main);
})();
