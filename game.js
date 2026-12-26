import * as THREE from 'https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js';
import {WORLD,TOTAL_REGIONS} from './world-data.js';

const $=id=>document.getElementById(id), canvas=$('view');
let scene,camera,renderer,player,weapon,clock,started=false,paused=false,dead=false;
let hp=100,stamina=100,souls=0,level=1,heals=3,shards=0,lostSouls=0,remainsPos=null,remainsMesh=null,autosaveTimer=0,bossHealth=420,attackCooldown=0,dodgeTime=0,invuln=0,parryTime=0,toastTimer=0,lockedEnemy=null,checkpoint={x:0,z:8};
const keys={},enemies=[],decor=[],pickups=[],world={size:150},move={x:0,y:0};
const v=(x,y,z)=>new THREE.Vector3(x,y,z);
function toast(s){$('toast').textContent=s;$('toast').style.opacity=1;toastTimer=2.4}
const SAVE_KEY='infinity_wild_world_save_v2';
function syncInventory(){if($('invheals'))$('invheals').textContent=heals;if($('invsouls'))$('invsouls').textContent=souls;if($('invshards'))$('invshards').textContent=shards}
function saveGame(){if(!player)return;try{localStorage.setItem(SAVE_KEY,JSON.stringify({version:2,hp,souls,level,heals,shards,lostSouls,remainsPos,x:player.position.x,z:player.position.z,checkpoint}))}catch(e){console.warn('Save failed',e)}}
function placeRemains(){if(remainsMesh)scene.remove(remainsMesh);remainsMesh=null;if(!remainsPos||!lostSouls)return;remainsMesh=new THREE.Group();const crystal=new THREE.Mesh(new THREE.OctahedronGeometry(.48),new THREE.MeshStandardMaterial({color:'#d6b66b',emissive:'#75521d',emissiveIntensity:1.1,metalness:.65,roughness:.25}));crystal.position.y=1;remainsMesh.add(crystal);const light=new THREE.PointLight('#e7bd68',1.8,5);light.position.y=1;remainsMesh.add(light);remainsMesh.position.set(remainsPos.x,0,remainsPos.z);scene.add(remainsMesh)}
function die(){if(dead)return;dead=true;lostSouls=souls;souls=0;remainsPos={x:player.position.x,z:player.position.z};player.position.set(checkpoint.x,0,checkpoint.z);hp=100;stamina=100;placeRemains();saveGame();$('dead').classList.remove('hidden')}
function loadGame(){try{const d=JSON.parse(localStorage.getItem(SAVE_KEY)||'null');if(!d||d.version!==2)return;hp=Math.max(1,Math.min(100,d.hp||100));souls=Math.max(0,d.souls||0);level=Math.max(1,d.level||1);heals=Math.max(0,Math.min(3,d.heals??3));shards=Math.max(0,d.shards||0);lostSouls=Math.max(0,d.lostSouls||0);remainsPos=d.remainsPos||null;checkpoint=d.checkpoint||checkpoint;player.position.set(Number(d.x)||0,0,Number(d.z)||8);placeRemains();toast('تم تحميل رحلتك السابقة')}catch(e){console.warn('Save data could not be loaded',e)}}
function parry(){if(!started||paused||dead||stamina<15)return;stamina-=15;parryTime=.42;toast('استعد للصد في اللحظة المناسبة');updateHUD()}
function lockTarget(){const alive=enemies.filter(e=>e.alive);if(!alive.length){lockedEnemy=null;toast('لا يوجد هدف قريب');return}if(lockedEnemy&&lockedEnemy.alive){lockedEnemy=null;toast('تم إلغاء قفل الهدف');return}lockedEnemy=alive.sort((a,b)=>player.position.distanceTo(a.mesh.position)-player.position.distanceTo(b.mesh.position))[0];toast('تم قفل الهدف');}
function bar(id,n){$(id).style.width=Math.max(0,n)+'%'}
function makeSurfaceTexture(base,seed=1){
 const c=document.createElement('canvas');c.width=c.height=256;const ctx=c.getContext('2d');
 ctx.fillStyle=base;ctx.fillRect(0,0,256,256);
 let n=seed;const rand=()=>{n=(n*1664525+1013904223)>>>0;return n/4294967296};
 for(let i=0;i<2600;i++){const a=rand(),x=rand()*256,y=rand()*256,r=.4+rand()*2.2;ctx.globalAlpha=.035+rand()*.12;ctx.fillStyle=a>.5?'#eee8d8':'#090a0b';ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);ctx.fill()}
 ctx.globalAlpha=1;const t=new THREE.CanvasTexture(c);t.wrapS=t.wrapT=THREE.RepeatWrapping;t.colorSpace=THREE.SRGBColorSpace;t.anisotropy=4;return t;
}
function mat(color,rough=1,metal=0,texture=null){return new THREE.MeshStandardMaterial({color,roughness:rough,metalness:metal,map:texture||null})}
const groundTex=makeSurfaceTexture('#555047',7);groundTex.repeat.set(9,18);
const stoneTex=makeSurfaceTexture('#625d54',13);stoneTex.repeat.set(2,2);
const woodTex=makeSurfaceTexture('#38271e',23);woodTex.repeat.set(2,3);
const armorTex=makeSurfaceTexture('#34383c',31);armorTex.repeat.set(1.5,1.5);
const mats={ground:mat('#b4aa91',1,0,groundTex),dark:mat('#17191b'),stone:mat('#b1a99c',.94,0,stoneTex),wood:mat('#9b8068',.9,0,woodTex),leaf:mat('#26382b'),gold:mat('#b69a60',.35,.65),enemy:mat('#5d2525'),armor:mat('#a2a8ad',.48,.62,armorTex)};
function box(x,y,z,sx,sy,sz,m){const o=new THREE.Mesh(new THREE.BoxGeometry(sx,sy,sz),m);o.position.set(x,y,z);o.castShadow=true;o.receiveShadow=true;scene.add(o);return o}
function tree(x,z,h=5){const g=new THREE.Group();let trunk=new THREE.Mesh(new THREE.CylinderGeometry(.18,.38,h*.55,7),mats.wood);trunk.position.y=h*.27;trunk.castShadow=true;g.add(trunk);for(let i=0;i<3;i++){let crown=new THREE.Mesh(new THREE.ConeGeometry(h*(.34-i*.045),h*.48,7),mats.leaf);crown.position.y=h*(.53+i*.15);crown.castShadow=true;g.add(crown)}g.position.set(x,0,z);scene.add(g);decor.push(g)}
function makeHumanoid(color,boss=false){const g=new THREE.Group(),body=new THREE.Mesh(new THREE.CapsuleGeometry(boss?.68:.42,boss?1.1:.8,5,8),mat(color,.65,.25));body.position.y=boss?1.45:1.05;body.castShadow=true;g.add(body);const head=new THREE.Mesh(new THREE.SphereGeometry(boss?.42:.27,12,10),mat('#8b7968'));head.position.y=boss?2.45:1.85;g.add(head);const eyeMat=new THREE.MeshBasicMaterial({color:boss?'#ff3a22':'#d54b35'});for(const x of [-.11,.11]){const eye=new THREE.Mesh(new THREE.SphereGeometry(.045,6,6),eyeMat);eye.position.set(x,boss?2.48:1.88,.24);g.add(eye)}const blade=new THREE.Mesh(new THREE.BoxGeometry(boss?.16:.09,boss?2.1:1.25,.13),mat('#aaa99c',.25,.8));blade.position.set(boss?-.9:-.57,boss?1.5:1.05,.05);blade.rotation.z=.3;g.add(blade);return g}
function addEnemy(x,z,boss=false){const mesh=makeHumanoid(boss?'#4b3436':'#453b38',boss);mesh.position.set(x,0,z);scene.add(mesh);const variant=enemies.length%3;mesh.scale.setScalar(boss?1.42:(variant===0?.86:variant===1?1:1.16));const maxHp=boss?bossHealth:(variant===2?145:variant===0?78:100);const e={mesh,boss,variant,hp:maxHp,max:maxHp,alive:true,attack:1.5,windup:0,stun:0,home:v(x,0,z),speed:boss?2.1:(variant===0?1.85:variant===1?1.25:.88),phase:1};enemies.push(e);return e}
function addPickup(x,z,type){
 const color=type==='souls'?'#79c8ff':type==='shard'?'#d8b56a':'#7bd69b';
 const mesh=new THREE.Mesh(new THREE.OctahedronGeometry(.42),new THREE.MeshStandardMaterial({color,emissive:color,emissiveIntensity:1.1,metalness:.55,roughness:.25}));
 mesh.position.set(x,.8,z);mesh.castShadow=true;scene.add(mesh);
 const light=new THREE.PointLight(color,1.15,4);light.position.set(x,1,z);scene.add(light);
 pickups.push({mesh,light,type,baseY:.8,phase:Math.random()*6});
}
function buildWorld(){
 scene=new THREE.Scene();scene.background=new THREE.Color('#62675f');scene.fog=new THREE.FogExp2('#62675f',.014);
 camera=new THREE.PerspectiveCamera(62,innerWidth/innerHeight,.1,250);
 renderer=new THREE.WebGLRenderer({canvas,antialias:true,powerPreference:'high-performance'});renderer.setPixelRatio(Math.min(devicePixelRatio,1.5));renderer.setSize(innerWidth,innerHeight);renderer.outputColorSpace=THREE.SRGBColorSpace;renderer.toneMapping=THREE.ACESFilmicToneMapping;renderer.toneMappingExposure=1.12;renderer.shadowMap.enabled=true;renderer.shadowMap.type=THREE.PCFSoftShadowMap;
 scene.add(new THREE.HemisphereLight('#c8d2d0','#29231e',2));
 const sun=new THREE.DirectionalLight('#ffe2b2',2.1);sun.position.set(-30,55,20);sun.castShadow=true;sun.shadow.mapSize.set(1024,1024);sun.shadow.camera.left=-55;sun.shadow.camera.right=55;sun.shadow.camera.top=65;sun.shadow.camera.bottom=-65;sun.shadow.bias=-.00018;scene.add(sun);
 const floor=new THREE.Mesh(new THREE.PlaneGeometry(190,190),mats.ground);floor.rotation.x=-Math.PI/2;floor.receiveShadow=true;scene.add(floor);
 // winding path
 const path=box(0,.015,0,9,.03,130,mat('#555047'));path.position.y=.015;
 for(let i=0;i<95;i++){let x=(Math.random()-.5)*145,z=(Math.random()-.5)*145;if(Math.abs(x)<8)continue;tree(x,z,3.5+Math.random()*4)}
 // graveyard and broken walls
 for(let i=0;i<18;i++){let x=(Math.random()-.5)*25,z=-20-Math.random()*38;box(x,.55,z,.65,1.1,.28,mats.stone);box(x,.15,z,.95,.25,.55,mats.dark)}
 for(let i=0;i<12;i++){let x=-18+i*3.3;box(x,1,-48,2.8,2.2,.9,mats.stone)}
 // ruins arch
 box(-8,3,-34,1,6,1,mats.stone);box(8,3,-34,1,6,1,mats.stone);box(0,6,-34,17,1,1,mats.stone);
 // campfire checkpoint
 const fire=new THREE.Group();let base=new THREE.Mesh(new THREE.CylinderGeometry(.8,.9,.25,8),mats.stone);base.position.y=.12;fire.add(base);let flame=new THREE.Mesh(new THREE.ConeGeometry(.35,1.35,7),new THREE.MeshBasicMaterial({color:'#ff8a32'}));flame.position.y=.9;fire.add(flame);fire.position.set(0,0,13);scene.add(fire);fire.userData.flame=flame;
 const fl=new THREE.PointLight('#ff7930',2.5,13);fl.position.set(0,1.4,13);scene.add(fl);
 addPickup(-5,-8,'souls');addPickup(8,-26,'shard');addPickup(-9,-39,'heal');addPickup(4,-49,'souls');
 player=new THREE.Group();const body=new THREE.Mesh(new THREE.CapsuleGeometry(.42,.9,5,8),mats.armor);body.position.y=1;body.castShadow=true;player.add(body);const head=new THREE.Mesh(new THREE.SphereGeometry(.27,12,10),mat('#b8a28b'));head.position.y=1.72;player.add(head);
 const cloak=new THREE.Mesh(new THREE.ConeGeometry(.5,1.3,6),mat('#241d20'));cloak.position.set(0,.75,-.22);cloak.rotation.x=-.18;player.add(cloak);
 weapon=new THREE.Group();const blade=new THREE.Mesh(new THREE.BoxGeometry(.1,1.25,.12),mat('#c5c5bd',.2,.85));blade.position.y=.65;weapon.add(blade);const guard=new THREE.Mesh(new THREE.BoxGeometry(.42,.08,.12),mats.gold);guard.position.y=.12;weapon.add(guard);weapon.position.set(.55,1,.2);weapon.rotation.z=-.5;player.add(weapon);
 player.position.set(0,0,8);scene.add(player);loadGame();
 addEnemy(5,-12);addEnemy(-7,-23);addEnemy(6,-29);addEnemy(-4,-41);const boss=addEnemy(0,-61,true);$('bossbar').classList.remove('hidden');
}
function updateHUD(){bar('hp',hp);bar('st',stamina);$('souls').textContent='◈ '+souls;$('lvl').textContent=level;bar('bossHp',bossHealth);syncInventory()}
function hurt(n){if(invuln>0||dead)return;hp=Math.max(0,hp-n);invuln=.65;updateHUD();if(hp<=0)die()}
function attack(heavy=false){if(!started||paused||dead||attackCooldown>0)return;const cost=heavy?34:19;if(stamina<cost){toast('لا توجد قدرة كافية');return}stamina-=cost;attackCooldown=heavy?.9:.48;weapon.rotation.x=-1.2;setTimeout(()=>{if(weapon)weapon.rotation.x=0},150);let target=null,dist=999;for(const e of enemies){if(!e.alive)continue;const d=player.position.distanceTo(e.mesh.position);if(d<=(heavy?4.4:3.1)&&d<dist){dist=d;target=e}}if(target){const dmg=heavy?75:38;target.hp-=dmg;toast(heavy?'ضربة ثقيلة!':'ضربة!');if(target.boss){bossHealth=Math.max(0,target.hp);bar('bossHp',bossHealth)}if(target.hp<=0){target.alive=false;scene.remove(target.mesh);souls+=target.boss?500:(target.variant===2?90:55);shards+=target.boss?5:1;addPickup(target.mesh.position.x,target.mesh.position.z,'souls');if(Math.random()<.22)addPickup(target.mesh.position.x+1.2,target.mesh.position.z+.8,'heal');if(target.boss){$('bossbar').classList.add('hidden');toast('سقط حارس المقبرة • الطريق إلى المدينة مفتوح');checkpoint={x:0,z:-52};saveGame();}else toast('هُزم العدو • +55 روح');if(souls>=250&&level===1){level=2;toast('ارتقيت إلى المستوى الثاني')}if(lockedEnemy===target)lockedEnemy=null;saveGame()}}updateHUD()}
function dodge(){if(!started||paused||dead||stamina<25||dodgeTime>0)return;stamina-=25;dodgeTime=.32;invuln=.48;const dir=new THREE.Vector3(move.x,0,move.y);if(dir.length()<.1)dir.set(0,0,1);dir.normalize();player.position.addScaledVector(dir,3.3);updateHUD()}
function heal(){if(heals<=0||hp>=100){toast('لا يمكن استخدام العلاج');return}heals--;hp=Math.min(100,hp+42);updateHUD();saveGame();toast('استعدت جزءاً من صحتك • المتبقي '+heals)}
function interact(){for(let i=pickups.length-1;i>=0;i--){const p=pickups[i];if(player.position.distanceTo(p.mesh.position)<2.7){if(p.type==='souls')souls+=85;else if(p.type==='shard')shards+=1;else heals=Math.min(3,heals+1);scene.remove(p.mesh);scene.remove(p.light);pickups.splice(i,1);updateHUD();saveGame();toast(p.type==='souls'?'جمعت 85 روحاً':p.type==='shard'?'حصلت على شظية رماد':'حصلت على جرعة علاج');return}}if(remainsMesh&&player.position.distanceTo(remainsMesh.position)<3.2){souls+=lostSouls;lostSouls=0;remainsPos=null;scene.remove(remainsMesh);remainsMesh=null;updateHUD();saveGame();toast('استعدت أرواحك المفقودة!')}else if(player.position.distanceTo(v(0,0,13))<4){checkpoint={x:0,z:8};player.position.set(checkpoint.x,0,checkpoint.z);hp=100;stamina=100;heals=3;enemies.forEach(e=>{if(!e.alive&&!e.boss){e.alive=true;e.hp=e.max;scene.add(e.mesh);e.mesh.position.copy(e.home)}});updateHUD();saveGame();toast('استرحت عند شعلة الرماد • تم استعادة الصحة وحفظ التقدم')}else if(player.position.distanceTo(v(0,0,-61))<7)toast('حارس المقبرة يحرس الطريق… اقترب بحذر');else toast('لا يوجد شيء للتفاعل هنا')}
function animate(){
 requestAnimationFrame(animate);if(!renderer)return;const dt=Math.min(clock.getDelta(),.04);if(started&&!paused&&!dead){
 autosaveTimer+=dt;if(autosaveTimer>=12){autosaveTimer=0;saveGame()}attackCooldown=Math.max(0,attackCooldown-dt);dodgeTime=Math.max(0,dodgeTime-dt);invuln=Math.max(0,invuln-dt);parryTime=Math.max(0,parryTime-dt);stamina=Math.min(100,stamina+dt*13);if(toastTimer>0&&(toastTimer-=dt)<=0)$('toast').style.opacity=0;
 const forward=new THREE.Vector3(move.x,0,move.y);if(keys.KeyW||keys.ArrowUp)forward.z-=1;if(keys.KeyS||keys.ArrowDown)forward.z+=1;if(keys.KeyA||keys.ArrowLeft)forward.x-=1;if(keys.KeyD||keys.ArrowRight)forward.x+=1;
 if(forward.length()>1)forward.normalize();if(forward.length()>.04){const speed= dodgeTime>0?13:5.2;player.position.addScaledVector(forward,speed*dt);player.rotation.y=Math.atan2(forward.x,forward.z)}
 player.position.x=THREE.MathUtils.clamp(player.position.x,-85,85);player.position.z=THREE.MathUtils.clamp(player.position.z,-85,85);
 for(const e of enemies){if(!e.alive)continue;if(e.stun>0){e.stun-=dt;continue}const delta=player.position.clone().sub(e.mesh.position);const d=delta.length();if(d<17){delta.y=0;delta.normalize();e.mesh.position.addScaledVector(delta,e.speed*dt);e.mesh.lookAt(player.position);e.attack-=dt;
 const enraged=e.boss&&e.hp<=e.max*.5;
 if(enraged&&e.phase===1){e.phase=2;e.speed=2.85;toast('حارس المقبرة دخل طور الغضب!');}
 const reach=e.boss?(enraged?3.35:2.65):(e.variant===0?1.85:2.15);
 if(d<reach+1.1&&e.attack<=0&&e.windup<=0){e.windup=e.boss?(enraged?.62:.9):.58;e.mesh.userData.winding=true;toast(e.boss?'احذر! ضربة الحارس الثقيلة':'العدو يستعد للهجوم');}
 if(e.windup>0){
   e.windup-=dt;
   e.mesh.scale.setScalar((e.boss?1.42:(e.variant===0?.86:e.variant===1?1:1.16))*(1+Math.max(0,e.windup)*.12));
   if(e.windup<=0){
     e.mesh.scale.setScalar(e.boss?1.42:(e.variant===0?.86:e.variant===1?1:1.16));
     e.mesh.userData.winding=false;
     const now=player.position.distanceTo(e.mesh.position);
     if(now<reach){
       if(parryTime>0){e.stun=e.boss?2.6:2.0;e.attack=e.boss?1.25:1.7;souls+=e.boss?35:20;toast('صد مثالي! +أرواح');parryTime=0;updateHUD();saveGame();}
       else {hurt(e.boss?(enraged?25:19):(e.variant===2?16:11));const push=player.position.clone().sub(e.mesh.position).setY(0).normalize();player.position.addScaledVector(push,e.boss?1.25:.65);}
     }
     e.attack=e.boss?(enraged?1.05:1.65):(e.variant===0?1.55:2.1);
   }
 }}}
 for(const p of pickups){p.mesh.rotation.y+=dt*1.4;p.mesh.position.y=p.baseY+Math.sin(clock.elapsedTime*2+p.phase)*.16;p.light.intensity=1+Math.sin(clock.elapsedTime*3+p.phase)*.25;}
 bar('st',stamina);
 const desired=v(player.position.x,player.position.y+5.2,player.position.z+9.5);camera.position.lerp(desired,.11);camera.lookAt(lockedEnemy&&lockedEnemy.alive?lockedEnemy.mesh.position.x:player.position.x,lockedEnemy&&lockedEnemy.alive?1.5:1.1,lockedEnemy&&lockedEnemy.alive?lockedEnemy.mesh.position.z:player.position.z-2.2);
 if(player.position.z<-35&&player.position.z>-43&&Math.abs(player.position.x)<9)toastTimer=Math.max(toastTimer,.01);
 }
 renderer.render(scene,camera);
}
function start(){if(started)return;started=true;try{if(document.documentElement.requestFullscreen)document.documentElement.requestFullscreen().catch(()=>{});if(screen.orientation&&screen.orientation.lock)screen.orientation.lock('landscape').catch(()=>{});}catch(e){}$('menu').classList.add('hidden');$('game').style.display='block';clock=new THREE.Clock();animate();toast('اتبع الطريق بين القبور… وابحث عن شعلة الرماد');}
$('start').onclick=start;$('pause').onclick=()=>{if(!started||dead)return;paused=true;$('pauseMenu').classList.remove('hidden')};$('resume').onclick=()=>{paused=false;$('pauseMenu').classList.add('hidden')};$('restart').onclick=()=>location.reload();$('retry').onclick=()=>location.reload();
document.querySelectorAll('[data-act]').forEach(b=>{const fn=()=>({attack:()=>attack(false),heavy:()=>attack(true),dodge,heal,interact,parry,lock:lockTarget}[b.dataset.act]());b.addEventListener('pointerdown',e=>{e.preventDefault();fn()})});
addEventListener('keydown',e=>{keys[e.code]=true;if(e.code==='Space'){e.preventDefault();attack()}if(e.code==='ShiftLeft')dodge();if(e.code==='KeyE')interact();if(e.code==='KeyQ')heal();if(e.code==='KeyR')parry();if(e.code==='Tab'){e.preventDefault();lockTarget()}});addEventListener('keyup',e=>keys[e.code]=false);
const stick=$('stick'),nub=$('nub');let stickId=null;stick.addEventListener('pointerdown',e=>{stickId=e.pointerId;stick.setPointerCapture(stickId);moveStick(e)});stick.addEventListener('pointermove',e=>{if(e.pointerId===stickId)moveStick(e)});function moveStick(e){const r=stick.getBoundingClientRect(),cx=r.left+r.width/2,cy=r.top+r.height/2,dx=e.clientX-cx,dy=e.clientY-cy,len=Math.min(42,Math.hypot(dx,dy)),a=Math.atan2(dy,dx);move.x=Math.cos(a)*len/42;move.y=Math.sin(a)*len/42;nub.style.left=(r.width/2-24+Math.cos(a)*len)+'px';nub.style.top=(r.height/2-24+Math.sin(a)*len)+'px'}function resetStick(){stickId=null;move.x=0;move.y=0;nub.style.left='37px';nub.style.top='37px'}stick.addEventListener('pointerup',resetStick);stick.addEventListener('pointercancel',resetStick);
$('bag').onclick=()=>{$('inventory').classList.remove('hidden');syncInventory();paused=true};$('closeInv').onclick=()=>{$('inventory').classList.add('hidden');paused=false};
function renderAtlas(){const host=$('atlasList');if(!host)return;host.innerHTML=WORLD.map(realm=>'<section class="atlasRealm"><h3>'+realm.name+'</h3>'+realm.regions.map(r=>'<div class="atlasRegion"><span>'+String(r.id).padStart(2,'0')+'. '+r.name+'</span><small>'+(r.id===1?'متاحة تجريبياً':'مقفلة')+' · الزعيم: '+r.boss+'</small></div>').join('')+'</section>').join('')}
$('atlas').onclick=()=>{renderAtlas();$('atlasPanel').classList.remove('hidden');paused=true};$('closeAtlas').onclick=()=>{$('atlasPanel').classList.add('hidden');paused=false};
addEventListener('pagehide',saveGame);document.addEventListener('visibilitychange',()=>{if(document.hidden)saveGame()});
addEventListener('resize',()=>{if(camera&&renderer){camera.aspect=innerWidth/innerHeight;camera.updateProjectionMatrix();renderer.setSize(innerWidth,innerHeight)}});
try{buildWorld();$('boot').style.display='none';$('game').style.display='block';$('menu').classList.remove('hidden')}catch(e){$('boot').innerHTML='<p>تعذر تشغيل محرك 3D. تحقق من اتصال الإنترنت ثم أعد تحميل الصفحة.</p><small>'+e.message+'</small>'}
