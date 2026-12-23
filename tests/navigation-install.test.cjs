'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const read=p=>fs.readFileSync(path.join(__dirname,'..',p),'utf8'),nav=read('assets/topbar.js'),legacy=read('assets/site.js'),css=read('assets/navigation-install.css');
test('Workspace link is present in toolbar and overlay',()=>{assert.ok(nav.includes("link('Workspace','login.html',left)"));assert.ok(nav.includes("link('Workspace','login.html',overlay)"));});
test('shared toolbar has one theme owner and no second mobile theme button',()=>{assert.ok(nav.includes("dataset.themeOwner='shared-toolbar'"));assert.ok(!nav.includes('const mobileTheme='));assert.ok(nav.includes("right.append(button)"));});
test('legacy listener yields to shared theme ownership',()=>{assert.ok(legacy.includes('event.currentTarget.dataset.themeOwner!=="shared-toolbar"'));});
test('compact mode keeps Subscribe in menu',()=>{assert.ok(nav.includes('Subscribe Free'));assert.ok(css.includes('.site-actions>.nav-cta{display:none!important}'));});
test('keyboard and resize behavior remain present',()=>{assert.ok(nav.includes("e.key==='Escape'"));assert.ok(nav.includes("e.key!=='Tab'"));});
