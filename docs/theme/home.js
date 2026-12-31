// Runs the slides, plays the drawings when they are seen, and copies the text beside a button. Without this
// script, the names still switch the samples, and everything is shown.
try{const saved=localStorage.getItem('theme');if(saved)document.documentElement.dataset.theme=saved}catch{}
document.addEventListener('DOMContentLoaded',()=>{
const pick=document.querySelector('.pick'),hold=pick.querySelector('.hold'),all=[...pick.querySelectorAll('input')]
const calm=matchMedia('(prefers-reduced-motion:reduce)')
let stopped=false,busy=false
const held=()=>pick.classList.toggle('held',stopped||busy)
const run=()=>{pick.classList.toggle('auto',!calm.matches);hold.hidden=calm.matches}
calm.onchange=run;run()
// The bar is the clock: when it is full, the next package comes.
pick.addEventListener('animationend',e=>{
  if(e.animationName!=='stay')return
  step(1)
})
// After the last word the line goes on to the first one again, and then jumps back to its start, which looks the same.
let last=0,jump
const moved=()=>{
  const now=all.findIndex(i=>i.checked),wrap=last===all.length-1&&now===0
  clearTimeout(jump);last=now
  pick.classList.toggle('wrap',wrap)
  if(wrap)jump=setTimeout(()=>{
    pick.classList.add('snap');pick.classList.remove('wrap')
    pick.offsetWidth
    pick.classList.remove('snap')
  },650)
}
const step=by=>{
  pick.classList.remove('keys')
  all[(all.findIndex(i=>i.checked)+by+all.length)%all.length].checked=true
  moved()
}
pick.addEventListener('change',moved)
moved()
// Where each word begins, in em, so that it stays right at every size and with every typeface.
const roll=pick.querySelector('.roll'),measure=()=>{
  if(!roll.offsetWidth)return
  const size=parseFloat(getComputedStyle(roll).fontSize),words=[...roll.children]
  for(let i=0;i<=all.length;i++)pick.style.setProperty('--x'+i,(words[0].offsetLeft-words[i].offsetLeft)/size+'em')
}
// On phones, a tap on "blood" or on the word that is shown brings the next package. The other words bring their own.
pick.querySelector('.words').addEventListener('click',e=>{
  if(!roll.offsetWidth||e.target.tagName==='INPUT')return
  const label=e.target.closest('label')
  if(label?!label.control.checked:!e.target.closest('.stem'))return
  e.preventDefault()
  step(1)
})
document.fonts.ready.then(measure);addEventListener('resize',measure)
hold.onclick=()=>{
  stopped=!stopped;held()
  hold.setAttribute('aria-pressed',stopped)
}
// It waits while somebody points at a package or uses the keyboard in it, and while nobody sees it.
const stage=pick.querySelector('.views')
let from=null
stage.addEventListener('pointerdown',e=>{from=e.pointerType==='touch'?e.clientX:null})
stage.addEventListener('pointercancel',()=>{from=null})
stage.addEventListener('pointerup',e=>{
  if(from!==null&&Math.abs(e.clientX-from)>48)step(e.clientX<from?1:-1)
  from=null
})
let over=false
const look=()=>{busy=over||pick.contains(document.activeElement)&&document.activeElement!==hold&&document.activeElement.matches(':focus-visible');held()}
stage.addEventListener('pointerenter',e=>{over=e.pointerType==='mouse';look()})
stage.addEventListener('pointerleave',()=>{over=false;look()})
pick.addEventListener('focusin',look)
pick.addEventListener('focusout',()=>setTimeout(look))
pick.addEventListener('keydown',()=>pick.classList.add('keys'))
pick.addEventListener('pointerdown',()=>pick.classList.remove('keys'))
new IntersectionObserver(([e])=>pick.classList.toggle('away',!e.isIntersecting)).observe(pick)
for(const b of document.querySelectorAll('.copy')){
  const box=b.parentElement,said=box.querySelector('[role=alert]')
  b.hidden=false
  b.onclick=async()=>{
    b.disabled=true;said.textContent=''
    try{
      await navigator.clipboard.writeText(box.querySelector('code').textContent)
      b.classList.add('ok');b.setAttribute('aria-label','Copied')
      setTimeout(()=>{b.classList.remove('ok');b.removeAttribute('aria-label');b.disabled=false},1600)
    }catch{
      said.textContent='The browser blocked copying. Select the text and copy it.'
      b.disabled=false
    }
  }
}
// A drawing plays when it comes on the screen, and again when it comes back. Below the screen it waits for that.
const seen=new IntersectionObserver(all=>{
  for(const {target:t,intersectionRatio:r,isIntersecting:on} of all){
    if(r>=.4)t.classList.replace('wait','run')
    else if(!on)t.classList.replace('run','wait')||t.classList.add('wait')
  }
},{threshold:[0,.4]})
if(!calm.matches)for(const part of document.querySelectorAll('.play'))seen.observe(part)
})
