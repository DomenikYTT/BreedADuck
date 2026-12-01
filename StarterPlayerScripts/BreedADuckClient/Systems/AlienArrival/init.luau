local Duck=require(game.ReplicatedStorage.BreedADuck.Build.DuckBuilder)
local DuelCast=require(script.Parent.DuelCast)
local Sfx = require(script.Parent.Sfx)
local Light = game:GetService("Lighting")
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local sin, cos, pi = math.sin, math.cos, math.pi
local neon = Enum.Material.Neon
local mint, ink, hull = rgb(116,255,207), rgb(26,22,47), rgb(93,103,132)
local sand, clay = rgb(231,185,147), rgb(151,99,88)
return function(scene, info)
	local origin = V(0,5000,0)
	local island = V(390,0,0)
	local rng = Random.new(414)
	local function part(name,size,pos,color,ball,mat,parent)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color = name,size,color
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true,false,false,false
		if ball then
			local mesh=Instance.new("SpecialMesh",p)
			mesh.MeshType=Enum.MeshType.Sphere
		end
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Position = origin + pos
		p.Parent = parent or scene.folder
		return p
	end
	local function actor(definition,scale,shiny)
		local rig=Duck.build(definition,{shiny=shiny==true})
		Duck.setScale(rig,scale)
		rig.model.Parent=scene.folder
		return rig
	end
	local function scenery(name,offset)
		local model=script[name]:Clone()
		model:PivotTo(CF(origin+offset))
		model.Parent=scene.folder
	end
	local grade=Instance.new("ColorCorrectionEffect")
	grade.Name="Arrival • painted shadows"
	grade.Saturation=-0.22
	grade.Contrast=.055
	grade.TintColor=rgb(240,242,255)
	grade.Parent=workspace.CurrentCamera
	scene.folder.Destroying:Once(function() grade:Destroy() end)
	local atmosphere = Light:FindFirstChildOfClass("Atmosphere")
	if atmosphere then atmosphere.Density=0 atmosphere.Haze=0 end
	Light.ClockTime, Light.OutdoorAmbient, Light.Ambient = 2.1,rgb(142,149,170),rgb(94,93,114)
	local earth = V(10,24,-74)
	local disc=part("Earth • painted cloud deck",V(45,45,.06),earth,ink)
	disc.Transparency=1
	local canvas=Instance.new("SurfaceGui",disc)
	canvas.Face=Enum.NormalId.Back
	canvas.SizingMode=Enum.SurfaceGuiSizingMode.FixedSize
	canvas.CanvasSize=Vector2.new(512,512)
	canvas.LightInfluence=0
	canvas.Brightness=0.85
	for i,row in require(script.PaintedEarth) do
		local strip=Instance.new("Frame")
		strip.BorderSizePixel=0
		strip.Position=UDim2.fromOffset(row[1]*4,(i-1)*4)
		strip.Size=UDim2.fromOffset((row[2]-row[1]+1)*4,4)
		strip.BackgroundColor3=Color3.new(1,1,1)
		local stops={}
		for _,k in row[3] do table.insert(stops,ColorSequenceKeypoint.new(k[1],rgb(k[2],k[3],k[4]))) end
		local gradient=Instance.new("UIGradient",strip)
		gradient.Color=ColorSequence.new(stops)
		strip.Parent=canvas
	end
	local space=part("Night sky",V(1800,1200,1),V(0,40,-148),rgb(22,25,46),false,Enum.Material.SmoothPlastic)
	space.CastShadow=false
	for i=1,85 do
		local d=rng:NextNumber(0.14,0.53)
		part("Star",V(d,d,d),V(rng:NextNumber(-140,140),rng:NextNumber(-14,95),-115),rgb(212,220,251),true,neon)
	end
	scenery("Tranquillity shelf",Vector3.zero)
	for i=1,30 do
		local x,z=rng:NextNumber(-30,30),rng:NextNumber(-17,11)
		if math.abs(x)>6 or math.abs(z)>4 then
			local d=rng:NextNumber(.25,1.4)
			local stone=part("Basalt spall",V(d*1.8,d*.6,d),V(x,.01,z),rgb(106,100,124),true,Enum.Material.Slate)
			stone.CFrame*=A(.18,x,.13)
		end
	end
	local ship=script.MothSurveyor:Clone()
	ship.Parent=scene.folder
	-- Separate running lights give the saucer's bank a readable direction in silhouette.
	for j=0,11 do
		local a=2*pi*j/12
		local marker=part("Rim running light",V(.48,.11,.19),Vector3.zero,j%4==0 and rgb(247,158,89) or mint,false,neon,ship)
		marker.CFrame=CF(6.03*cos(a),.24,6.03*sin(a))*A(0,-a+pi/2,0)
	end
	local tracks=require(script.FlightTracks)
	local function shot(index,u)
		local keys=tracks[index]
		local k=math.min(math.floor(u*(#keys-1))+1,#keys-1)
		while k>1 and keys[k][1]>u do k-=1 end
		while k<#keys-1 and keys[k+1][1]<u do k+=1 end
		local from,to=keys[k],keys[k+1]
		local blend=math.clamp((u-from[1])/(to[1]-from[1]),0,1)
		local function vector(first)
			return V(from[first],from[first+1],from[first+2]):Lerp(V(to[first],to[first+1],to[first+2]),blend)
		end
		local eye=origin+vector(6)
		scene.cam.cf=CFrame.lookAt(eye,eye+vector(9),vector(12))
		scene.cam.fov=from[15]+(to[15]-from[15])*blend
		ship:PivotTo(CF(origin+vector(2))*A(0,0,from[5]+(to[5]-from[5])*blend))
	end
	local nozzle=part("Ion wake",V(0.2,0.2,0.2),Vector3.zero,mint,false,nil,ship)
	nozzle.Transparency=1
	local wake=Instance.new("Trail",nozzle)
	for i,x in {-1.1,1.1} do
		local mount=Instance.new("Attachment",nozzle)
		mount.Position=V(x,-0.8,1.9)
		wake["Attachment"..(i-1)]=mount
	end
	nozzle.CFrame=ship:GetPivot()
	wake.Color=ColorSequence.new(mint,rgb(103,93,231))
	wake.Transparency=NumberSequence.new(0.25,1)
	wake.WidthScale=NumberSequence.new(1,0)
	wake.LightEmission=0.85
	wake.Lifetime=0.28
	local star=actor(DuelCast.star,.61)
	local shadow=actor(DuelCast.shadow,.61)
	local alien=actor(info.duck,.66,info.shiny)
	local pose=Duck.newPose()
	local function place(rig,p,yaw)
		Duck.place(rig,CF(origin+p)*A(0,yaw,0),pose)
	end
	local ctx={set=scene.folder,swords={}}
	for i,rig in {star,shadow} do
		ctx.swords[i]=DuelCast.buildSword(ctx,i==1 and "star" or "shadow",{rig=rig},rig.scale)
	end
	local function duel(t)
		local thrust=math.clamp((t-.76)/.55,0,1)
		thrust=thrust*thrust*(3-2*thrust)
		local recoil=math.clamp((t-1.43)/.72,0,1)
		for i,rig in {star,shadow} do
			local side=i==1 and -1 or 1
			local leap=sin(pi*thrust)*(i==1 and .85 or .4)
			local p=V(side*(6.2-2.35*thrust+2.4*recoil),leap+.44*sin(pi*recoil),i==1 and -.12 or .12)
			pose.wing=.36+.74*thrust-.4*recoil
			pose.pitch=.14-.29*thrust
			pose.roll=side*.15*sin(pi*thrust)
			pose.headYaw=.12*side
			place(rig,p,side*pi/2)
			local sword=ctx.swords[i]
			local windup=math.clamp(t/.72,0,1)
			sword.pose.pitch=math.rad(24+34*windup-160*thrust+72*recoil)
			sword.pose.yaw=math.rad(side*(12+35*thrust-42*recoil))
			sword.pose.roll=side*.22
			sword.contact=origin+V(0,3.4,.94)
			sword.contactWeight=thrust*(1-recoil)
		end
		DuelCast.placeSwords(ctx)
	end
	local islandSet=Instance.new("Folder",scene.folder)
	islandSet.Name="Tidal island"
	local sea=part("Twilight water",V(690,2,690),island-V(0,3.7,0),rgb(67,109,121))
	sea.Material=Enum.Material.SmoothPlastic
	sea.Parent=islandSet
	sea.Transparency=1
	scenery("Tide pools",island)
	-- Layered offshore cliffs hold the horizon through the camera's reverse angle.
	for i=1,19 do
		local a=i*2.4
		local dist=88+(i%4)*16
		local d=11+i%6*2
		local bank=part("Coastal headland",V(d*3,d*.9,d*1.8),island+V(cos(a)*dist,-4,sin(a)*dist),i%2==0 and rgb(98,114,128) or rgb(126,133,143),true,Enum.Material.Slate)
		bank.CFrame*=A(.08,a,.15)
	end
	for i=1,7 do
		local a=i*2.4
		local base=island+V(cos(a)*24,-.65,-3+sin(a)*16)
		for j=0,4 do
			local trunk=part("Palm bark",V(1.61,.72-j*.065,.72-j*.065),base+V(.055*j*j,.72+1.39*j,0),rgb(116+j*5,89+j*4,79+j*3))
			trunk.Shape=Enum.PartType.Cylinder
			trunk.CFrame*=A(0,0,pi/2)
			trunk.CFrame*=A(0,0,-.07*j)
		end
		for j=1,7 do
			local angle=j*2*pi/7+a
			local direction=V(sin(angle),0,cos(angle))
			for k=1,3 do
				local f=k/3
				local leaf=part("Palm blade",V(1.5-.29*k,.18,3.5-.25*k),base+V(1,6.4+sin(f*pi)*.95,0)+direction*(f*4.5-.45),j%2==0 and rgb(72,112,99) or rgb(99,136,109),true)
				leaf.CFrame*=A(0,angle,0)*A(.9*f-.5,0,.12*sin(j))
			end
		end
	end
	for i=1,37 do
		local a=i*2.4
		local d=31+(i%5)
		local line=part("Wash at shoreline",V(2.8+i%7,.06,.14+i%3*.08),island+V(d*cos(a),-2.58,d*.78*sin(a)),rgb(175,201,182),true)
		line.CFrame*=A(0,-a-pi/2,0)
	end
	local ramp=part("Boarding ramp",V(3.1,0.22,6),island+V(0,-5,6),hull)
	local rampStrips={}
	for i,x in {-1.42,1.42} do
		rampStrips[i]=part("Ramp guide light",V(.07,.045,5.7),island-V(0,5,0),mint,false,neon)
	end
	local shadowPad=part("Landing shadow",V(11,0.09,10),island+V(0,0.03,0),clay,true)
	local function smoke(name,c)
		local p=Instance.new("ParticleEmitter")
		p.Name=name
		p.Texture="rbxasset://textures/particles/smoke_main.dds"
		p.Rate=0
		p.Color=ColorSequence.new(c)
		p.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,0.3),NumberSequenceKeypoint.new(1,1)})
		p.Size=NumberSequence.new(1.5,6)
		p.Lifetime=NumberRange.new(0.6,1.35)
		p.Speed=NumberRange.new(5,11)
		p.SpreadAngle=Vector2.new(22,22)
		p.Rotation=NumberRange.new(-180,180)
		p.RotSpeed=NumberRange.new(-55,55)
		p.Parent=shadowPad
		return p
	end
	local dust=smoke("Ochre downwash",sand)
	-- Two broken brush rings skim the sand ahead of the heavier grit.
	local rings={}
	for band=1,2 do
		local knots={}
		for i=1,17 do
			local a=(i-1)*pi/8
			local knot=Instance.new("Attachment",shadowPad)
			local jitter=rng:NextNumber(0.92,1.06)
			table.insert(knots,{mount=knot,dir=V(cos(a)*jitter,0,sin(a)*jitter)})
			if i>1 and i%5~=band then
				local brush=Instance.new("Beam")
				brush.Attachment0=knots[i-1].mount
				brush.Attachment1=knot
				brush.FaceCamera=true
				brush.Color=ColorSequence.new(band==1 and rgb(255,219,173) or clay)
				brush.Width0,brush.Width1=0.17*band,0.035
				brush.Enabled=false
				brush.Parent=knot
				knots[i].brush=brush
			end
		end
		table.insert(rings,knots)
	end
	local rubble={}
	for i=1,26 do
		local a=i*2.4
		local d=rng:NextNumber(0.15,0.5)
		local stone=part("Impact debris",V(d,d*0.55,d),island-V(0,5,0),clay)
		table.insert(rubble,{stone,V(cos(a),0,sin(a)),rng:NextNumber(3,10)})
	end
	local function beat(duration,frame)
		local elapsed=0
		frame(0)
		while elapsed<duration and not scene.skip do
			local dt=game:GetService("RunService").RenderStepped:Wait()
			elapsed=math.min(duration,elapsed+dt)
			frame(elapsed/duration)
		end
		return not scene.skip
	end
	local function sound(n,s,v) Sfx.play(n,s,v) end

	duel(0)
	place(alien,island-V(0,15,0),pi)
	sound("arrivalEngine",0.8,0.62)
	if not beat(2.5,function(u)
		shot(1,u)
	end) then return false end
	local strokes={}
	for i=1,13 do
		local a=i*2.4
		local ray=part("Clash ink stroke",V(0.09,0.12,1),Vector3.zero,i%3==0 and ink or rgb(255,231,175),false,neon)
		ray.Transparency=1
		table.insert(strokes,{ray,V(cos(a),sin(a),0.12),1+i%4})
	end
	local impactGrade=Instance.new("ColorCorrectionEffect")
	impactGrade.Name="Clash ink exposure"
	impactGrade.Enabled=false
	impactGrade.Parent=workspace.CurrentCamera
	scene.folder.Destroying:Once(function() impactGrade:Destroy() end)
	local hit=false
	if not beat(2.55,function(u)
		local t=u*2.55
		duel(t)
		shot(2,u)
		if t>=1.35 and not hit then
			hit=true
			sound("arrivalClash",1.12,0.95)
			sound("ding",0.72,0.9)
		end
		impactGrade.Enabled=t>=1.35 and t<1.44
		impactGrade.Saturation=-1
		impactGrade.Contrast=0.86
		local age=(t-1.35)/0.28
		if age>=0 then
			for _,stroke in strokes do
				local ray,dir,len=table.unpack(stroke)
				if age<1 then
					local p=origin+V(0,3.4,.94)+dir*(1+age*len)
					ray.Size=V(0.1,0.14,(1-age)*len+0.1)
					ray.CFrame=CFrame.lookAt(p,p+dir)
				end
				ray.Transparency=math.min(age,1)
			end
		end
		scene.cam.shake=math.max(0,1-math.abs(t-1.36)*9)*0.43
	end) then return false end
	impactGrade.Enabled=false
	sound("arrivalPass",0.89,1)
	if not beat(1.2,function(u)
		shot(3,u)
	end) then return false end
	wake.Enabled=false
	grade.TintColor=rgb(255,233,210)
	grade.Saturation=-.28
	space:Destroy()
	disc:Destroy()
	sea.Transparency=0
	Light.ClockTime=17.8
	Light.OutdoorAmbient=rgb(155,143,151)
	if not beat(2.5,function(u)
		shot(4,u)
		dust.Rate=math.max(0,(u-0.52)*80)
	end) then return false end
	dust.Rate=0
	sound("arrivalImpact",0.72,1)
	sound("arrivalGravel",0.9,0.8)
	for i=1,10 do
		local a=i*pi/5
		local att=Instance.new("Attachment",shadowPad)
		att.CFrame=CFrame.lookAt(V(cos(a)*3,0,sin(a)*3),V(cos(a)*6,0.85,sin(a)*6))*A(-pi/2,0,0)
		local puff=dust:Clone()
		puff.Parent=att
		puff:Emit(5)
	end
	if not beat(1.45,function(u)
		scene.cam.shake=0.38*(1-u)^5
		shot(5,u)
		for band,knots in rings do
			local age=math.clamp(u*1.75-(band-1)*0.13,0,1)
			for _,k in knots do
				k.mount.Position=k.dir*(3+age*(14-band*2))+V(0,0.1+sin(pi*age)*0.8,0)
				if k.brush then
					k.brush.Enabled=age>0 and age<0.98
					k.brush.Transparency=NumberSequence.new(0.12+0.88*age)
				end
			end
		end
		for _,r in rubble do
			r[1].CFrame=CF(origin+island+r[2]*(3+r[3]*u)+V(0,3.4*sin(pi*u)-0.4*u,0))*A(u*6,u*4,0)
		end
		ramp.CFrame=CF(origin+island+V(0,0.9,5.65+1.1*u))*A(0.3*u,0,0)
		for i,x in {-1.42,1.42} do rampStrips[i].CFrame=ramp.CFrame*CF(x,.15,0) end
	end) then return false end
	pose=Duck.newPose()
	local start=island+V(0,1.42,6.48)
	local anchor=part("Question cue",V(0.1,0.1,0.1),start+V(0,4.25,0),mint)
	anchor.Transparency=1
	local gui=Instance.new("BillboardGui",anchor)
	gui.Size=UDim2.fromOffset(48,48)
	gui.AlwaysOnTop=true
	local q=Instance.new("TextLabel",gui)
	q.Size=UDim2.fromScale(1,1)
	q.BackgroundTransparency=1
	q.Text,q.Font,q.TextScaled="?",Enum.Font.GothamBlack,true
	q.TextColor3,q.TextStrokeColor3,q.TextStrokeTransparency=mint,ink,0
	sound("bloop",1.35,0.8)
	if not beat(1.15,function(u)
		pose.headYaw=0.36*sin(u*pi*1.4)
		pose.headPitch=-0.12*sin(u*pi)
		place(alien,start,pi)
		shot(6,u)
		q.Rotation=-14+12*u
		q.TextTransparency=math.clamp((u-0.8)*5,0,1)
	end) then return false end
	gui.Enabled=false
	local footDust=dust:Clone()
	footDust.Parent=anchor
	footDust.Size=NumberSequence.new(0.22,0.85)
	footDust.Lifetime=NumberRange.new(0.28,0.47)
	footDust.Speed=NumberRange.new(0.5,1.2)
	local focus=Instance.new("DepthOfFieldEffect")
	focus.Name="Walkout focus"
	focus.InFocusRadius=4.5
	focus.FocusDistance=12
	focus.FarIntensity=.65
	focus.NearIntensity=.12
	focus.Parent=workspace.CurrentCamera
	scene.folder.Destroying:Once(function() focus:Destroy() end)
	local step=0
	return beat(3.2,function(u)
		local phase=u*pi*8
		local p=start+V(0,-1.48*math.min(1,u*1.7),7.2*u)
		pose.headYaw=.28+.15*cos(phase)
		pose.bob=0.12*math.abs(sin(phase))
		pose.roll=0.085*sin(phase)
		pose.wing=0.12+0.12*cos(phase)
		pose.strideL,pose.strideR=0.36*sin(phase),-0.36*sin(phase)
		pose.liftL,pose.liftR=0.23*math.max(0,sin(phase)),0.23*math.max(0,-sin(phase))
		place(alien,p,pi)
		shot(7,u)
		local foot=math.floor(u*8)
		if foot>step then
			step=foot
			anchor.Position=origin+p+V((step%2-0.5)*0.55,0.1,0)
			footDust:Emit(3)
			sound("tok",0.67+0.08*(step%2),0.38)
		end
	end)
end