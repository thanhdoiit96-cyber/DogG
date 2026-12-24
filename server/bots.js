import {schedule} from "./zone.js"
import {give,gunFor} from "./supplies.js"
const distance=(a,b)=>Math.hypot(...a.map((x,i)=>x-b[i]))
const broadcast=(m,msg,skip)=>{for(const q of m.players) if(q!==skip) q.send(msg)}

export class BotServer {
  constructor(lobby) {
    this.lobby=lobby
    this.matches=new WeakMap()
  }

  ensure(m,now) {
    if (m.botFilled || m.custom) return
    if (!m.botEligible && now<m.botDeadline) return
    m.botFilled=true
    const bots=[]
    let number=1
    while (m.alive<30) {
      let side=-1
      let offset=-1
      for(let candidate=0;candidate<10 && side<0;candidate++) {
        const occupied=m.roster.filter(r=>r.side===candidate).length
        if(occupied<3){side=candidate;offset=occupied}
      }
      if(side<0) break
      const bot={
        id:"bot_"+crypto.randomUUID().slice(0,10),
        name:"BOT-"+String(number).padStart(2,"0"),
        bot:true,send(){},team:{key:"BOT-"+number,members:[]},account:null
      }
      number++
      this.lobby.seat(m,bot,side,offset)
      bot.bag=new Map([["melee",1],["gun0",1],["ammo0",180],["ammo3",2],["ammo4",2],["kits",3]])
      bot.weapon="gun0"
      bot.pos=[
        side*8-36+(number%3)*2.2,
        0,
        (offset*8)-8+(number%5)*1.7
      ]
      bot.phase="plane"
      bot.botState={lastShot:now,lastGrenade:0,target:null,rescue:null,index:number-1}
      bots.push(bot)
    }
    this.matches.set(m,{bots,updated:now})
    m.rule=schedule(m.alive)
    for(const bot of bots)
      for(const p of m.players) if(!p.bot) p.send({op:"joined",member:m.roster.find(r=>r.id===bot.id),rule:m.rule,alive:m.alive})
  }

  tick(m,now) {
    if(!m.airborne || m.over) return
    const state=this.matches.get(m)
    if(!state) return
    for(const bot of state.bots) {
      if(!bot.alive || bot.down) continue
      if(bot.phase==="chute"){
        bot.pos=bot.pos||[0,0,0]
        if(now>=bot.jumpAt+45000){
          bot.phase="ground"
        }else{
          broadcast(m,{op:"state",id:bot.id,pos:bot.pos,pose:[0,0,0,0,0,bot.hp],weapon:"melee",armor:{},phase:"chute"})
          continue
        }
      }
      if(bot.phase!=="ground") continue
      if(bot.pos){
        let pickup=null
        let pickupKey=null
        let nearest=3.6
        for(const [key,row] of m.loot){
          if(!row?.pos || row.ready>now || row.side===bot.side) continue
          const gap=distance(bot.pos,row.pos)
          if(gap<nearest){
            nearest=gap
            pickup=row
            pickupKey=key
          }
        }
        if(pickup && pickupKey){
          give(bot,pickup)
          m.loot.delete(pickupKey)
          if(gunFor(pickup.item)) bot.weapon=pickup.item
          broadcast(m,{op:"taken",key:pickupKey})
        }
      }
      const enemies=[...m.players].filter(p=>p!==bot&&p.alive&&p.side!==bot.side&&p.phase==="ground"&&!p.down)
      const mates=[...m.players].filter(p=>p!==bot&&p.alive&&p.side===bot.side&&p.down)
      if(mates.length){
        mates.sort((a,b)=>distance(bot.pos,a.pos)-distance(bot.pos,b.pos))
        const mate=mates[0]
        if(mate.pos && distance(bot.pos,mate.pos)<2.8){
          if(!bot.botState.rescue || bot.botState.rescue.id!==mate.id)
            bot.botState.rescue={id:mate.id,start:now}
          if(now-bot.botState.rescue.start>=6000){
            this.lobby.revive(mate)
            bot.botState.rescue=null
          }
          continue
        }
      }
      bot.botState.rescue=null
      if(bot.hp<50 && bot.bag.get("kits")>0){
        bot.bag.set("kits",bot.bag.get("kits")-1)
        bot.hp=Math.min(100,bot.hp+75)
      }
      const available=enemies.filter(p=>p.pos)
      if(!available.length) continue
      const target=available[bot.botState.index%available.length]
      if(!target) continue
      const gap=distance(bot.pos,target.pos)
      if(gap>2.5){
        const scale=Math.min(0.12,gap/35)
        bot.pos=[
          bot.pos[0]+(target.pos[0]-bot.pos[0])*scale,
          target.pos[1],
          bot.pos[2]+(target.pos[2]-bot.pos[2])*scale
        ]
      }
      const to=[target.pos[0]-bot.pos[0],target.pos[2]-bot.pos[2]]
      const facing=Math.atan2(to[0],-to[1])
      const pose=[facing,0,0,0,0,bot.hp]
      broadcast(m,{op:"state",id:bot.id,pos:bot.pos,pose,weapon:bot.weapon,armor:{},phase:"ground"})
      if(gap<45 && now-(bot.botState.lastShot||0)>900){
        bot.botState.lastShot=now
        broadcast(m,{op:"shot",id:bot.id,weapon:bot.weapon,to:target.pos,quiet:false})
        if(gap<35 && Math.random()<0.48)
          this.lobby.hurt(target,bot,Math.floor(8+Math.random()*12),false,"gun0",now,bot.pos)
      }
      if(gap<18 && now-(bot.botState.lastGrenade||0)>9000 && bot.bag.get("ammo3")>0){
        bot.botState.lastGrenade=now
        bot.bag.set("ammo3",bot.bag.get("ammo3")-1)
        broadcast(m,{op:"blast",id:bot.id,pos:target.pos,smoke:false})
        for(const enemy of enemies)
          if(enemy.pos && distance(enemy.pos,target.pos)<6)
            this.lobby.hurt(enemy,bot,24,false,"frag",now,target.pos)
      }
    }
  }

  remove(m) {
    this.matches.delete(m)
  }
}
