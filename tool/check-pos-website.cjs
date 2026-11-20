// Standalone browser verification: Node 22+, an installed Chrome, no npm packages.
const assert = require('node:assert/strict');
const http = require('node:http');
const fs = require('node:fs/promises');
const path = require('node:path');
const os = require('node:os');
const { spawn } = require('node:child_process');
const root = path.resolve(__dirname, '../website');
const mime = { '.html': 'text/html; charset=utf-8', '.css': 'text/css', '.js': 'text/javascript', '.png': 'image/png', '.webp': 'image/webp', '.ttf': 'font/ttf', '.json': 'application/json' };
(async () => {
  const profile = await fs.mkdtemp(path.join(os.tmpdir(), 'cave-pos-browser-'));
  const output = process.argv[2] || path.join(os.tmpdir(), 'cave-pos-website-preview');
  await fs.mkdir(output, { recursive: true });
  const server = http.createServer(async (req, res) => {
    try {
      const pathname = decodeURIComponent(new URL(req.url, 'http://localhost').pathname);
      let file = path.resolve(root, '.' + (pathname === '/' ? '/index.html' : pathname));
      if (!file.startsWith(root + path.sep)) { res.writeHead(403).end(); return; }
      if (!path.extname(file)) file += '.html';
      const data = await fs.readFile(file);
      res.writeHead(200, { 'Content-Type': mime[path.extname(file)] || 'application/octet-stream' }).end(data);
    } catch (_) { res.writeHead(404).end(); }
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const origin = process.env.POS_WEBSITE_ORIGIN || `http://127.0.0.1:${server.address().port}`;
  const executable = process.env.CHROME_BIN || (process.platform === 'darwin'
    ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
    : process.platform === 'win32' ? 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe' : '/usr/bin/google-chrome');
  const chrome = spawn(executable, ['--headless', '--no-first-run', '--no-default-browser-check', '--disable-background-networking', '--disable-extensions', '--disable-sync', '--disable-component-update', `--user-data-dir=${profile}`, '--remote-debugging-port=0', '--remote-debugging-address=127.0.0.1', 'about:blank']);
  let ws;
  try {
    const debuggerURL = await new Promise((resolve, reject) => {
      let stderr = '';
      const timer = setTimeout(() => reject(new Error('Chrome did not start')), 15000);
      chrome.on('error', reject);
      chrome.on('exit', code => reject(new Error(`Chrome exited: ${code}`)));
      chrome.stderr.on('data', data => {
        stderr += data;
        const match = /DevTools listening on (ws:\/\/127\.0\.0\.1:[^\s]+)/.exec(stderr);
        if (match) { clearTimeout(timer); resolve(match[1]); }
      });
    });
    ws = new WebSocket(debuggerURL);
    await new Promise((resolve, reject) => { ws.onopen = resolve; ws.onerror = reject; });
    let sequence = 0;
    const pending = new Map();
    const exceptions = [];
    const resourceErrors = [];
    ws.onmessage = event => {
      const message = JSON.parse(event.data);
      if (message.method === 'Runtime.exceptionThrown') exceptions.push(message.params.exceptionDetails.text);
      if (message.method === 'Network.responseReceived' && message.params.response.status >= 400) {
        resourceErrors.push(`${message.params.response.status} ${message.params.response.url}`);
      }
      if (message.method === 'Runtime.consoleAPICalled' && message.params.type === 'error') {
        exceptions.push(message.params.args.map(arg => arg.value || arg.description).join(' '));
      }
      if (pending.has(message.id)) {
        const { resolve, reject, timer } = pending.get(message.id); clearTimeout(timer); pending.delete(message.id);
        message.error ? reject(new Error(JSON.stringify(message.error))) : resolve(message.result);
      }
    };
    const command = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
      const id = ++sequence;
      const timer = setTimeout(() => { pending.delete(id); reject(new Error(`Timed out: ${method}`)); }, 10000);
      pending.set(id, { resolve, reject, timer });
      ws.send(JSON.stringify({ id, method, params, ...(sessionId ? { sessionId } : {}) }));
    });
    const { targetId } = await command('Target.createTarget', { url: 'about:blank' });
    const { sessionId } = await command('Target.attachToTarget', { targetId, flatten: true });
    const send = (method, params) => command(method, params, sessionId);
    const evaluate = async expression => {
      const result = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true });
      if (result.exceptionDetails) throw new Error(result.exceptionDetails.text);
      return result.result.value;
    };
    await send('Page.enable'); await send('Runtime.enable'); await send('Network.enable');
    // The device is light unless a scenario says otherwise (not the host's own setting).
    await send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: 'light' }] });
    const navigate = async page => {
      await send('Page.navigate', { url: origin + page });
      await evaluate(`new Promise(resolve => { if (document.readyState === 'complete') resolve(); else window.addEventListener('load', resolve, { once: true }); }).then(() => document.fonts.ready).then(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))`);
    };
    await navigate('/');
    const check = async (language, theme, width) => {
      const result = await evaluate(`({language: document.documentElement.lang, direction: document.documentElement.dir, theme: document.documentElement.dataset.shown, width: Math.max(document.documentElement.scrollWidth, document.body.scrollWidth), heading: document.querySelector('h1').textContent, missing: [...document.querySelectorAll('[data-i18n]')].filter(el => !el.textContent.trim()).length})`);
      assert.equal(result.language, language); assert.equal(result.direction, language === 'ar' ? 'rtl' : 'ltr'); assert.equal(result.theme, theme);
      assert.ok(result.width <= width + 1, `Page overflow: ${result.width} > ${width}`); assert.equal(result.missing, 0);
      if (language === 'ar') assert.match(result.heading, /[\u0600-\u06FF]/);
      const brand = await evaluate(`document.querySelector('[data-i18n="brand.name"]').textContent`);
      assert.equal(brand, language === 'ar' ? 'نقطة مبيع كهف' : 'Cave POS');
      const themeControl = await evaluate(`({icon: !!document.querySelector('#theme-toggle svg'), label: document.getElementById('theme-toggle').getAttribute('aria-label'), text: document.getElementById('theme-toggle').textContent.trim()})`);
      assert.ok(themeControl.icon); assert.ok(themeControl.label); assert.equal(themeControl.text, '');
      if (language === 'en') {
        const guest = await evaluate(`document.querySelector('[data-i18n="index.guest_title"]')?.textContent || null`);
        if (guest) assert.equal(guest, 'Guest');
      }
    };
    // Inspect actual browser transforms, not a raster repaint or generated UI.
    const checkHeroScene = async (language, theme, width) => {
      const result = await evaluate(`(async () => {
        const scene=document.querySelector('.hero-scene');
        const image=scene.querySelector('.hero-scene__screen');
        await image.decode();
        await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
        const config=window.cavePosHeroScene;
        const viewport=scene.getBoundingClientRect();
        const canvas=scene.querySelector('.hero-scene__canvas');
        const mask=scene.querySelector('.hero-scene__screen-mask');
        const cover=new DOMMatrix(getComputedStyle(canvas).transform);
        const plane=new DOMMatrix(getComputedStyle(mask).transform);
        const inline=mask.getAttribute('style');
        const declared=inline.slice(inline.indexOf('(')+1,inline.lastIndexOf(')')).split(',').map(Number);
        const projected=[[0,0],[1440,0],[1440,900],[0,900]].map(([x,y])=>{
          const point=plane.transformPoint(new DOMPoint(x,y));return [point.x/point.w,point.y/point.w];
        });
        const declaredProjected=[[0,0],[1440,0],[1440,900],[0,900]].map(([x,y])=>{
          const w=declared[3]*x+declared[7]*y+declared[15];
          return [(declared[0]*x+declared[4]*y+declared[12])/w,(declared[1]*x+declared[5]*y+declared[13])/w];
        });
        // Zero-size probes observe the browser's real projected corners, without
        // reparsing the rounded CSS matrix string. Removed before every proof image.
        const canvasBounds=canvas.getBoundingClientRect();
        const actualProjected=[[0,0],[1440,0],[1440,900],[0,900]].map(([x,y])=>{
          const point=document.createElement('span');
          point.style.cssText='position:absolute;width:0;height:0;left:'+x+'px;top:'+y+'px';
          mask.appendChild(point);const bounds=point.getBoundingClientRect();point.remove();
          return [(bounds.left-canvasBounds.left)/cover.a,(bounds.top-canvasBounds.top)/cover.a];
        });
        const screenBounds=image.getBoundingClientRect();
        const style=getComputedStyle(image);
        return {theme:scene.dataset.sceneTheme,ready:scene.dataset.screenReady,
          source:image.src,imageWidth:image.naturalWidth,imageHeight:image.naturalHeight,
          viewport:{width:viewport.width,height:viewport.height},
          scale:cover.a,left:cover.e,top:cover.f,matrix:getComputedStyle(mask).transform,declared:mask.getAttribute('style'),declaredProjected,actualProjected,projected,expected:config.scenes[scene.dataset.sceneTheme].quad,
          photo:getComputedStyle(scene.querySelector('.hero-scene__photo')).backgroundImage,
          photoPath:config.scenes[scene.dataset.sceneTheme].photo,
          foreground:getComputedStyle(scene.querySelector('.hero-scene__foreground')).clipPath,
          maskColor:getComputedStyle(mask).backgroundColor,rounding:getComputedStyle(mask).borderRadius,
          visible:style.visibility,filter:style.filter,opacity:style.opacity,
          intersects:screenBounds.right>viewport.left && screenBounds.left<viewport.right && screenBounds.bottom>viewport.top && screenBounds.top<viewport.bottom,
          ariaHidden:scene.getAttribute('aria-hidden'),
          themeColors:[...document.querySelectorAll('meta[name="theme-color"]')].map(meta=>meta.content),
        };
      })()`);
      assert.equal(result.theme,theme);assert.equal(result.ready,'true');
      assert.equal(result.imageWidth,1440);assert.equal(result.imageHeight,900);
      assert.equal(new URL(result.source).pathname,`/assets/screenshots/pos-${language}-${theme}.webp`);
      assert.equal(new URL(result.source).searchParams.get('v'),'screens-20261119');
      assert.equal(result.ariaHidden,'true');assert.equal(result.visible,'visible');
      assert.equal(result.filter,'none');assert.equal(result.opacity,'1');assert.ok(result.intersects);
      assert.match(result.foreground,/^polygon\(/);assert.equal(result.rounding,'2px');
      assert.ok(result.photo.includes(result.photoPath));
      const mobile=width<900;
      if(mobile)assert.equal(result.viewport.height,290);
      const scale=Math.max(result.viewport.width/1672,result.viewport.height/941);
      assert.ok(Math.abs(result.scale-scale)<0.00001);
      assert.ok(Math.abs(result.left-(result.viewport.width-1672*scale)*(mobile ? .78 : .5))<0.01);
      assert.ok(Math.abs(result.top-(result.viewport.height-941*scale)*(mobile ? .28 : .48))<0.01);
      for(let corner=0;corner<4;corner++)for(let axis=0;axis<2;axis++) {
        assert.ok(Math.abs(result.declaredProjected[corner][axis]-result.expected[corner][axis])<0.000001,JSON.stringify({declared:result.declared,declaredProjected:result.declaredProjected,expected:result.expected}));
        assert.ok(Math.abs(result.actualProjected[corner][axis]-result.expected[corner][axis])<0.02,JSON.stringify({actual:result.actualProjected,expected:result.expected}));
        // Chrome serializes the tiny perspective coefficients with limited
        // precision; the measured worst first-pass delta was 0.23 photo pixels.
        assert.ok(Math.abs(result.projected[corner][axis]-result.expected[corner][axis])<=0.5,JSON.stringify({corner,axis,projected:result.projected,expected:result.expected,matrix:result.matrix,declared:result.declared}));
      }
      const ground={light:'rgb(248, 248, 248)',dark:'rgb(16, 37, 45)',black:'rgb(29, 29, 27)'}[theme];
      assert.equal(result.maskColor,ground);
      assert.ok(result.themeColors.every(color=>color.toUpperCase()==={light:'#F8F8F8',dark:'#10252D',black:'#1D1D1B'}[theme]));
      const fallback=await evaluate(`(() => {
        const scene=document.querySelector('.hero-scene');
        const positioned=scene.dataset.positioned;
        delete scene.dataset.positioned;
        const hidden=getComputedStyle(scene.querySelector('.hero-scene__screen')).visibility;
        scene.dataset.positioned=positioned;
        return hidden;
      })()`);
      assert.equal(fallback,'hidden');
    };
    assert.equal(await evaluate(`document.querySelector('[data-i18n="index.platforms_title"]')`), null);
    // The customer display has its own section, with its screenshot in the gallery's naming.
    assert.equal(await evaluate(`!!document.querySelector('#customer-display [data-screenshot="display"]')`), true);
    assert.ok(await evaluate(`document.querySelector('#customer-display h2').textContent.trim().length > 5`));
    assert.equal(await evaluate(`document.querySelector('.shops-card .shops-logo').getAttribute('src')`), '/assets/logos/cave-shops-v2.png');
    // The theme control is a menu: open it and pick one.
    const pickTheme = async (name) => {
      await evaluate(`document.getElementById('theme-toggle').click();`);
      assert.equal(await evaluate(`document.getElementById('theme-menu').hidden`), false);
      assert.equal(await evaluate(`document.querySelectorAll('#theme-menu [role=menuitemradio]').length`), 4);
      await evaluate(`document.querySelector('#theme-menu [data-theme-choice="${name}"]').click();`);
      assert.equal(await evaluate(`document.getElementById('theme-menu').hidden`), true);
    };
    let scenarios = 0;
    for (const language of ['en', 'ar']) for (const theme of ['light', 'dark', 'black']) for (const width of [1440, 1280, 900, 768, 390, 375]) {
      await send('Emulation.setDeviceMetricsOverride', { width, height: 960, deviceScaleFactor: 1, mobile: false });
      await evaluate(`localStorage.setItem('cave-pos-lang', '${language}'); localStorage.setItem('cave-pos-theme', '${theme}');`);
      await navigate('/'); await check(language, theme, width); await checkHeroScene(language, theme, width);
      await evaluate(`document.getElementById('screenshots').scrollIntoView();`);
      const images = await evaluate(`Promise.all([...document.querySelectorAll('[data-screenshot]')].map(img => img.decode().then(() => ({width: img.naturalWidth, alt: img.alt, decorative: !!img.closest('[aria-hidden="true"]'), src: img.src}))))`);
      assert.equal(images.length, 5); // hero POS plane, three gallery screens and customer display
      for (const image of images) { assert.equal(image.width, 1440); assert.ok(image.alt || image.decorative); assert.ok(new URL(image.src).pathname.endsWith('-' + language + '-' + theme + '.webp'), image.src); assert.equal(new URL(image.src).searchParams.get('v'), 'screens-20261119'); }
      await evaluate(`document.querySelector('.screenshot-open').click();`);
      assert.equal(await evaluate(`document.getElementById('screenshot-dialog').open`), true);
      await send('Input.dispatchKeyEvent', {type: 'keyDown', key: 'Escape', code: 'Escape', windowsVirtualKeyCode: 27});
      await send('Input.dispatchKeyEvent', {type: 'keyUp', key: 'Escape', code: 'Escape', windowsVirtualKeyCode: 27});
      assert.equal(await evaluate(`document.getElementById('screenshot-dialog').open`), false);
      const galleryShot = await send('Page.captureScreenshot', {format: 'png'});
      await fs.writeFile(path.join(output, `${language}-${theme}-${width}-gallery.png`), Buffer.from(galleryShot.data, 'base64'));
      await evaluate(`window.scrollTo(0,0);`);
      const name = `${language}-${theme}-${width}`;
      const shot = await send('Page.captureScreenshot', { format: 'png' });
      await fs.writeFile(path.join(output, `${name}.png`), Buffer.from(shot.data, 'base64'));
      await evaluate(`document.getElementById('editions').scrollIntoView();`);
      const editions = await send('Page.captureScreenshot', { format: 'png' });
      await fs.writeFile(path.join(output, `${name}-editions.png`), Buffer.from(editions.data, 'base64'));
      scenarios++;
    }
    // Full-resolution scene proof exposes the physical display corners and
    // fingertip without the copy gradient. This style exists only in the test.
    for (const language of ['en','ar']) for (const theme of ['light','dark','black']) {
      await send('Emulation.setDeviceMetricsOverride',{width:1672,height:941,deviceScaleFactor:1,mobile:false});
      await evaluate(`localStorage.setItem('cave-pos-lang','${language}');localStorage.setItem('cave-pos-theme','${theme}');`);
      await navigate('/');
      await evaluate(`(() => { const style=document.createElement('style');style.textContent='body > header,.hero-copy,main > :not(.hero),.site-footer {display:none!important}.hero{min-height:941px;height:941px;padding:0}.hero::after{display:none}';document.head.appendChild(style); })()`);
      await checkHeroScene(language,theme,1672);
      const shot=await send('Page.captureScreenshot',{format:'png'});
      await fs.writeFile(path.join(output,`${language}-${theme}-scene-reference.png`),Buffer.from(shot.data,'base64'));
      scenarios++;
    }
    for (const language of ['en', 'ar']) for (const theme of ['light', 'dark', 'black']) for (const width of [1280, 768, 375, 320]) {
      await send('Emulation.setDeviceMetricsOverride', { width, height: 960, deviceScaleFactor: 1, mobile: false });
      await evaluate(`localStorage.setItem('cave-pos-lang', '${language}'); localStorage.setItem('cave-pos-theme', '${theme}');`);
      for (const page of ['/downloads', '/support', '/privacy', '/terms']) {
        await navigate(page); await check(language, theme, width);
        const assets = await evaluate(`Promise.all([...document.querySelectorAll('script[src],link[rel="stylesheet"],link[rel="icon"],link[rel="apple-touch-icon"],img[src]')].map(async el => { const url = el.src || el.href; const response = await fetch(url); return {url, status: response.status}; }))`);
        assert.ok(assets.every(asset => asset.status === 200), `Missing page assets: ${JSON.stringify(assets.filter(asset => asset.status !== 200))}`);
        // "Powered by Cave": the Cave mark and name are one link to cave.technology, localized.
        const powered = await evaluate(`({by: document.querySelector('.powered-by > span').textContent, name: document.querySelector('.powered-by-link').textContent, href: document.querySelector('.powered-by-link').href, mark: document.querySelector('.powered-by-link img').getAttribute('src')})`);
        assert.equal(powered.by, language === 'ar' ? 'مدعوم من' : 'Powered by');
        assert.equal(powered.name, language === 'ar' ? 'كهف' : 'Cave');
        assert.equal(powered.href, 'https://www.cave.technology/');
        assert.equal(powered.mark, '/assets/Cave-Logo.png');
        // The downloads route explains beta access; the footer stays at the page end.
        if (language === 'en') assert.equal(await evaluate(`document.querySelector('nav a[data-i18n="nav.downloads"]').textContent`), 'Beta access');
        assert.ok(await evaluate(`Math.abs(document.querySelector('.site-footer').getBoundingClientRect().bottom + scrollY - document.documentElement.scrollHeight) < 2`), 'Footer is not at the end of the page');
        // The footer links are evenly spaced: the footer's nav is not styled by the header's nav rules.
        const gaps = await evaluate(`(() => { const items = [...document.querySelectorAll('.footer-links a')].map(a => a.getBoundingClientRect()); const rows = items.filter(r => Math.abs(r.top - items[0].top) < 4).sort((a, b) => a.left - b.left); return rows.slice(1).map((r, i) => Math.round(r.left - rows[i].right)); })()`);
        assert.ok(gaps.every(gap => gap >= 22 && gap <= 26), `Footer link gaps should be 24px: ${gaps}`);
        // The link preview is the Cave POS picture, not the Cave mark.
        assert.deepEqual(await evaluate(`['meta[property="og:image"]', 'meta[name="twitter:image"]'].map(q => document.querySelector(q).content)`), ['https://pos.cave.technology/assets/og-cave-pos.png', 'https://pos.cave.technology/assets/og-cave-pos.png']);
        assert.equal(await evaluate(`fetch('/assets/og-cave-pos.png').then(r => r.status)`), 200);
        if (page === '/downloads') {
          const metadata = await evaluate(`({
            socialTitles: ['meta[property="og:title"]', 'meta[name="twitter:title"]'].map(q => document.querySelector(q).content),
            socialDescriptions: ['meta[property="og:description"]', 'meta[name="twitter:description"]'].map(q => document.querySelector(q).content),
            structured: [...document.querySelectorAll('script[type="application/ld+json"]')].map(tag => JSON.parse(tag.textContent))
          })`);
          assert.deepEqual(metadata.socialTitles, ['Cave POS beta availability', 'Cave POS beta availability']);
          assert.ok(metadata.socialDescriptions.every(text => text.includes('private macOS beta') && !text.includes('Download Cave POS')));
          assert.equal(metadata.structured.find(entry => entry['@type'] === 'WebPage').name, 'Cave POS beta availability');
          assert.equal(metadata.structured.find(entry => entry['@type'] === 'BreadcrumbList').itemListElement.at(-1).name, 'Beta availability');
          if (theme === 'dark' && ((language === 'en' && width === 1280) || (language === 'ar' && width === 375))) {
            const shot = await send('Page.captureScreenshot', {format:'png'});
            await fs.writeFile(path.join(output, `${language}-dark-${width}-beta.png`), Buffer.from(shot.data, 'base64'));
          }
          // Each platform carries its own mark.
          const marks = await evaluate(`[...document.querySelectorAll('.os-title use')].map(use => use.getAttribute('href'))`);
          assert.deepEqual(marks, ['/assets/os-icons.svg#apple', '/assets/os-icons.svg#windows', '/assets/os-icons.svg#linux']);
          assert.equal(await evaluate(`fetch('/assets/os-icons.svg').then(r => r.status)`), 200);
        }
        scenarios++;
      }
    }
    if (process.env.POS_WEBSITE_ORIGIN) {
      // Verify the actual hosting server's redirects, rather than the local
      // convenience server's approximation of clean URLs.
      for (const page of ['/downloads', '/support', '/privacy', '/terms']) {
        for (const suffix of ['/', '.html']) {
          const response = await fetch(origin + page + suffix);
          assert.equal(response.status, 200, `Broken page alias: ${page}${suffix}`);
          assert.equal(new URL(response.url).pathname, page);
        }
        scenarios++;
      }
    }
    await evaluate(`localStorage.setItem('cave-pos-lang', 'ar'); localStorage.setItem('cave-pos-theme', 'dark');`);
    await send('Emulation.setDeviceMetricsOverride', { width: 375, height: 960, deviceScaleFactor: 1, mobile: false });
    await navigate('/');
    await evaluate(`document.getElementById('lang-toggle').click();`);
    await pickTheme('black');
    await check('en', 'black', 375);
    assert.equal(await evaluate(`document.documentElement.dataset.variant`), 'black');
    assert.equal(await evaluate(`document.querySelector('#theme-menu [aria-checked=true]').dataset.themeChoice`), 'black');
    await navigate('/support'); await check('en', 'black', 375); scenarios++;
    // System follows the device (a light device here), Light is light.
    await pickTheme('auto');
    await check('en', 'light', 375);
    assert.equal(await evaluate(`localStorage.getItem('cave-pos-theme')`), 'auto');
    await pickTheme('light');
    await check('en', 'light', 375);
    assert.equal(await evaluate(`localStorage.getItem('cave-pos-theme')`), 'light');
    // The menu closes on Escape and on an outside click.
    await evaluate(`document.getElementById('theme-toggle').click();`);
    await evaluate(`document.getElementById('theme-menu').dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));`);
    assert.equal(await evaluate(`document.getElementById('theme-menu').hidden`), true);
    await evaluate(`document.getElementById('theme-toggle').click(); document.body.click();`);
    assert.equal(await evaluate(`document.getElementById('theme-menu').hidden`), true);
    // The footer carries the Cave POS logo, from its own file.
    assert.equal(await evaluate(`document.querySelector('.footer-logo').getAttribute('src')`), '/assets/logos/cave-pos.png');
    scenarios++;
    // System on a dark device shows the platform's default dark theme.
    for (const [platform, expected] of [['dark', 'dark'], ['black', 'black']]) {
      await send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: 'dark' }] });
      await evaluate(`localStorage.setItem('cave-pos-theme', 'auto'); localStorage.setItem('cave-pos-default-dark', '${platform}');`);
      await navigate('/support'); await check('en', expected, 375); scenarios++;
    }
    await send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: 'light' }] });
    await evaluate(`localStorage.removeItem('cave-pos-default-dark'); localStorage.setItem('cave-pos-theme', 'light');`);
    await navigate('/support'); await check('en', 'light', 375);
    // Stored locale variants must not flip Arabic back to LTR on navigation.
    await evaluate(`localStorage.setItem('cave-pos-lang', 'ar-LB');`);
    await navigate('/'); await check('ar', 'light', 375); scenarios++;
    // A blocked storage API must not prevent rendering or toggling language.
    const script = await send('Page.addScriptToEvaluateOnNewDocument', { source: `Object.defineProperty(window, 'localStorage', {get() {throw new DOMException('Storage blocked', 'SecurityError')}});` });
    await navigate('/'); await check('en', 'light', 375);
    await evaluate(`document.getElementById('lang-toggle').click();`); await check('ar', 'light', 375);
    await send('Page.removeScriptToEvaluateOnNewDocument', { identifier: script.identifier }); scenarios++;
    await navigate('/');
    await evaluate(`localStorage.setItem('cave-pos-lang', 'en'); localStorage.setItem('cave-pos-theme', 'light');`);
    for (const scenario of ['invalid', 'offline', 'stalled']) {
      const mock = await send('Page.addScriptToEvaluateOnNewDocument', { source: `
        const originalFetch = window.fetch;
        window.fetch = (url, options) => {
          if (!String(url).endsWith('/updates/latest.json')) return originalFetch(url, options);
          if ('${scenario}' === 'invalid') return Promise.resolve({ok: true, json: async () => ({version: ''})});
          if ('${scenario}' === 'offline') return Promise.reject(new TypeError('Offline'));
          return new Promise((resolve, reject) => options.signal.addEventListener('abort', () => reject(new DOMException('Aborted', 'AbortError')), {once: true}));
        };
      ` });
      await navigate('/');
      // A failed update check must not prevent language/theme interaction.
      await evaluate(`document.getElementById('lang-toggle').click();`);
      await check('ar', 'light', 375);
      if (scenario === 'stalled') await evaluate(`new Promise(resolve => setTimeout(resolve, 8200))`);
      assert.equal(await evaluate(`document.getElementById('latest-version-label').textContent`), 'سجل الإصدارات: غير متاح');
      await send('Page.removeScriptToEvaluateOnNewDocument', { identifier: mock.identifier });
      await evaluate(`localStorage.setItem('cave-pos-lang', 'en');`);
      scenarios++;
    }
    assert.deepEqual(exceptions, [], 'Uncaught website errors');
    assert.deepEqual(resourceErrors, [], 'Failed website resources');
    console.log(JSON.stringify({ passed: scenarios, screenshots: output, checked: ['English/Arabic', 'LTR/RTL', 'light/dark', 'mobile/desktop', 'all website pages', 'page assets', 'console errors', 'HTTP errors', 'persisted preferences', 'blocked localStorage'] }));
  } finally {
    if (ws) ws.close();
    chrome.kill('SIGTERM');
    server.closeAllConnections(); // Release the checker's own HTTP keep-alive sockets.
    await new Promise(resolve => server.close(resolve));
    const resolvedProfile = path.resolve(profile);
    assert.ok(resolvedProfile.startsWith(path.resolve(os.tmpdir()) + path.sep), 'Browser profile must be inside the temporary directory');
    await fs.rm(resolvedProfile, { recursive: true, force: true, maxRetries: 4, retryDelay: 100 });
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
