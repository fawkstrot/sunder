"""Check the Overview chart and Members predicate against the same roster."""


def run(lua):
    lua.execute("""
    local capAPI,playerAPI,secretAPI=GetMaxPlayerLevel,UnitLevel,issecretvalue
    local reads,requests=rosterReads,rosterRequests
    local ok,err=pcall(function()
      function GetMaxPlayerLevel()return 60 end
      function UnitLevel()return 56 end
      local members={}
      local function add(level,rank,index,zone,online)
        local i=#members+1
        members[i]={name="Player "..i,level=level,rank=rank,rankIndex=index,zone=zone,
          online=online,class="Mage",classFile="MAGE"}
      end
      add(60,"Founder",0,"City",true)
      add(59,"Officer",1,"City",true)
      add(50,"Officer",1,"City",true)
      add(51,"Officer",1,"City",true)
      add(58,"Officer",1,"Field",true)
      add(49,"Officer",1,"Field",false)
      add(40,"Member",2,"Field",false)
      add(39,"Member",2,"City",true)
      add(1,"Member",2,"Field",false)
      local g=setmetatable({members=members,infoTab="overview"},{__index=G})
      local all=g:GuildDashboardModel()
      assert(all.mode=="class" and all.groups and #all.groups==1,"missing shared chart groups")
      assert(all.groups[1].key=="MAGE" and all.groups[1].total==9 and all.online==6)
      assert(#all.zones[1].people==3 and all.zones[1].preview:find("+2",1,true))
      assert(g:GuildDashboardModel()==all,"cache miss for unchanged roster")
      g.infoGrouping="level"
      local levels=g:GuildDashboardModel()
      assert(levels.cap==60 and #levels.groups==4 and levels.maximum==4)
      for i,label in ipairs({"60","50–59","40–49","1–39"})do
        local row=levels.groups[i]
        assert(row.label==label)
        local n=0
        for _,person in ipairs(members)do
          if g:GuildGroupKey(person,levels.mode,levels.cap)==row.key then n=n+1 end
        end
        assert(row.total==n and n==({1,4,2,2})[i])
      end
      assert(levels.groups[3].count==0,"an offline-only level range must remain available")
      g.infoGroup=levels.groups[2].key
      local selected=g:GuildDashboardModel()
      assert(#selected.groups==4 and selected.zones[1].count==3 and selected.zones[2].count==1)
      g.infoGroup=nil
      g.infoZone="City"
      local city=g:GuildDashboardModel()
      assert(city.maximum==3 and city.total==9 and city.online==6 and #city.groups==3)
      assert(city.groups[1].count==1 and city.groups[2].count==3)
      g.infoGrouping="rank"
      local ranks=g:GuildDashboardModel()
      assert(ranks.groups[1].key==0 and ranks.groups[1].label=="Founder")
      assert(ranks.groups[2].count==3 and ranks.maximum==3 and #ranks.zones==2)
      local named=g:GuildGroupKey({rankIndex=999,rank="0"},"rank")
      assert(named~=0 and named~="0" and named~=g:GuildGroupKey({rankIndex=999,rank=""},"rank"))
      g.infoGroup=0
      local leader=g:GuildDashboardModel()
      assert(#leader.zones==1 and leader.zones[1].key=="City" and leader.zones[1].count==1)
      g.infoTab="members"
      local directory=g:GuildDashboardModel()
      assert(not directory.key and not directory.location and directory.groups[2].total==5)
      g.infoTab,g.infoZone,g.infoGroup="overview",nil,nil
      g.members={{name="Unknown",level=0,rankIndex=999,rank="",zone="",online=true}}
      for _,mode in ipairs({"rank","class","level"})do
        g.infoGrouping=mode
        local model=g:GuildDashboardModel()
        local row=assert(model.groups[1])
        assert(row.count==1 and row.label~="" and row.key==g:GuildGroupKey(g.members[1],mode,model.cap))
        assert(model.zones[1].key=="Location unavailable")
      end
      g.members=members
      local before=g:GuildDashboardModel()
      function GetMaxPlayerLevel()error("cap unavailable")end
      local after=g:GuildDashboardModel()
      assert(after~=before and not after.cap and after.total==9,"cap loss must invalidate cached groups")
      assert(after.groups[1].label~="60","a failed cap read must not infer a cap from the roster")
      GetMaxPlayerLevel=nil
      assert(not g:GuildLevelCap())
      function issecretvalue(value)return value==60 end
      for _,bad in ipairs({0,-1,55,60,59.5,math.huge,"60"})do
        GetMaxPlayerLevel=function()return bad end
        assert(not g:GuildLevelCap(),"invalid cap accepted")
      end
      assert(rosterReads==reads and rosterRequests==requests,"chart made extra roster calls")
    end)
    GetMaxPlayerLevel,UnitLevel,issecretvalue=capAPI,playerAPI,secretAPI
    assert(ok,err)
    """)
