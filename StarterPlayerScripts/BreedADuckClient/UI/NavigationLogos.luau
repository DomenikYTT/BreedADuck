local Logos = {}
local ink = "233449"
local cream = "FFF2C9"
local function draw(id, poly, oval, bar)
	if id == "Inventory" then
		-- A speckled mint egg opening along a gold zigzag.
		oval(50,52,62,78,ink)
		oval(50,51,54,70,"7DDCCA")
		oval(43,33,13,19,"CCFFEA",-26)
		oval(62,43,6,7,"42AA9F")
		poly("295B65",{21,51,35,57,43,48,53,58,65,48,77,52,75,64,65,80,50,87,36,81,26,69})
		poly("FFE7A1",{23,55,36,62,43,54,53,64,65,54,76,56,72,68,63,78,50,84,37,78,28,68})
		oval(40,71,6,5,"E9AD58")
		poly(cream,{78,15,81,22,88,25,81,28,78,35,75,28,68,25,75,22})
	elseif id == "Pets" then
		-- A companion with mismatched ears, a muzzle and a collar tag.
		oval(26,40,21,47,ink,-22)
		oval(26,39,14,38,"AE735D",-22)
		poly(ink,{55,32,69,13,77,15,83,45,68,49})
		poly("E5A579",{61,32,71,20,77,40})
		oval(51,52,60,56,ink)
		oval(51,51,53,49,"F5C995")
		oval(40,46,18,19,"BC8067")
		oval(40,48,6,8,ink)
		oval(62,48,6,8,ink)
		oval(51,60,24,16,cream)
		oval(51,55,9,6,ink)
		bar(35,72,66,71,8,ink)
		bar(36,71,65,70,4,"EE7999")
		oval(52,79,15,15,ink)
		oval(52,79,10,10,"FFD25A")
	elseif id == "Plot" then
		poly(ink,{16,47,49,19,84,47,79,54,75,53,75,82,25,82,25,53,21,55})
		poly("EBAC73",{30,47,50,30,70,47,70,77,30,77})
		poly("B65449",{19,47,49,23,81,47,77,50,49,30,23,51})
		poly("FF9480",{20,45,49,21,81,45,79,48,49,28,22,48})
		bar(40,36,59,36,3,cream)
		bar(45,40,55,40,3,cream)
		poly(ink,{37,54,63,54,63,78,37,78})
		poly("3A827C",{40,57,60,57,60,77,40,77})
		bar(42,59,58,75,3,cream)
		bar(58,59,42,75,3,cream)
		bar(18,81,82,81,6,ink)
		bar(18,79,82,79,3,"A9DE86")
	elseif id == "Settings" then
		-- Three mixer faders, each set to a different position.
		for i,x in {28,50,72} do
			bar(x,21,x,79,10,ink)
			bar(x,23,x,77,4,"B6CCF6")
			local y=({57,36,62})[i]
			oval(x,y,24,21,ink)
			oval(x,y-1,18,15,({"78E1CD","FFCD70","FD9AB1"})[i])
			bar(x-4,y-3,x+3,y-3,2,cream)
		end
	elseif id == "Shop" then
		-- Open handle and folded kraft-paper bag.
		bar(36,41,38,24,6,ink)
		bar(38,24,59,24,6,ink)
		bar(59,24,63,41,6,ink)
		poly(ink,{24,37,72,37,80,77,72,83,20,80})
		poly("FFDE9C",{28,42,67,42,70,76,25,75})
		poly("E69D59",{68,42,71,42,76,75,73,78})
		oval(48,60,19,22,"367F7F")
		oval(48,60,12,15,"9BE7CC")
	elseif id == "Vip" then
		poly(ink,{14,39,31,20,68,20,86,39,50,83})
		poly("A4F5E9",{20,39,33,25,66,25,80,39,50,75})
		poly("61C9DE",{20,40,38,40,49,73})
		poly("3185B3",{62,40,80,40,51,73})
		poly("E0FFEF",{36,26,49,26,39,37,24,37})
		poly("74D4D1",{52,26,65,26,76,37,61,37})
		bar(22,39,78,39,2,ink)
		poly("FFE698",{81,12,83,18,89,20,83,22,81,28,79,22,73,20,79,18})
	elseif id == "Quests" then
		poly(ink,{24,20,74,20,78,78,73,83,22,80})
		poly("F8EAC4",{29,26,69,26,73,76,27,75})
		bar(36,23,63,23,12,ink)
		bar(39,22,60,22,6,"EAA955")
		for _,y in {44,61} do
			bar(32,y,37,y+5,4,"218078")
			bar(37,y+5,45,y-5,4,"218078")
			bar(50,y,65,y,4,"51646A")
		end
	elseif id == "Titles" then
		poly(ink,{25,48,48,47,42,86,33,76,21,78})
		poly("629FBB",{29,54,44,53,39,77,34,71,26,73})
		poly(ink,{51,48,73,47,80,79,66,76,58,86})
		poly("73BBC6",{56,54,69,54,74,73,65,71,60,78})
		oval(50,43,56,57,ink)
		oval(50,42,47,47,"FFC35D")
		oval(50,42,36,36,"B86F40")
		poly("FFF1AE",{50,26,55,36,66,38,58,46,59,57,50,52,40,57,42,46,34,38,45,36})
	elseif id == "CandyEvent" then
		poly(ink,{11,62,16,43,39,48,49,58,30,80,26,72,17,75})
		poly("80E2D3",{16,61,20,48,37,52,41,58,30,71,28,66,20,69})
		poly(ink,{55,38,70,18,75,24,84,21,90,38,83,54,62,50})
		poly("9DF2DE",{62,38,71,24,74,30,81,27,85,38,80,48,65,46})
		oval(50,50,52,40,ink,-34)
		oval(50,50,45,33,"EA75A3",-34)
		bar(36,47,46,64,5,cream)
		bar(48,37,61,56,6,cream)
	elseif id == "Admin" then
		poly(ink,{14,24,36,36,49,14,64,36,87,24,81,58,72,73,50,88,28,74,19,58})
		poly("F8C45F",{20,32,38,43,49,22,62,43,80,32,75,55,25,55})
		poly("FFE5A0",{25,38,35,44,28,48})
		poly("C98347",{25,59,75,59,67,71,50,82,34,71})
		poly("FFE1A0",{30,61,70,61,65,67,50,77,36,67})
		poly(ink,{50,36,62,51,50,67,38,51})
		poly("50CAB6",{50,41,57,51,50,61,43,51})
		poly("BDFFEB",{50,41,50,52,43,51})
	end
end
local supported = {Inventory=true,Ducks=true,Pets=true,Plot=true,Settings=true,Admin=true,Shop=true,Vip=true,Quests=true,Titles=true,CandyEvent=true}
function Logos.mount(id,parent)
	if not supported[id] then return false end
	if id == "Ducks" then
		local cover = Instance.new("ImageLabel")
		cover.Name = "NavigationLogo"
		cover.BackgroundTransparency = 1
		cover.Size = UDim2.fromScale(1, 1)
		cover.ScaleType = Enum.ScaleType.Crop
		cover.Image = "rbxassetid://113072205809698" 
		cover.ZIndex = parent.ZIndex + 1
		local corner = Instance.new("UICorner")
		local border = parent:FindFirstChildOfClass("UICorner")
		corner.CornerRadius = border and border.CornerRadius or UDim.new(0.2, 0)
		corner.Parent = cover
		cover.Parent = parent
		return true
	end
	local frame=Instance.new("ViewportFrame")
	frame.ZIndex=parent.ZIndex+1
	frame.Name="NavigationLogo"
	frame.BackgroundTransparency=1
	frame.Size=UDim2.fromScale(1,1)
	frame.Ambient=Color3.new(1,1,1)
	frame.LightColor=Color3.new(0,0,0)
	local camera=Instance.new("Camera")
	camera.FieldOfView=5
	camera.CFrame=CFrame.new(50,-50,1145)
	camera.Parent=frame
	frame.CurrentCamera=camera
	local depth=0
	local function piece(class,color,size,cf)
		local p=Instance.new(class)
		p.Anchored=true
		p.CanCollide=false
		p.CanTouch=false
		p.CanQuery=false
		p.CastShadow=false
		p.Material=Enum.Material.SmoothPlastic
		p.Color=Color3.fromHex(color)
		p.Size=size
		p.CFrame=cf
		p.Parent=frame
		return p
	end
	local function oval(x,y,w,h,c,angle)
		depth+=0.12
		piece("Part",c,Vector3.new(w,h,0.08),CFrame.new(x,-y,depth)*CFrame.Angles(0,0,math.rad(-(angle or 0)))).Shape=Enum.PartType.Ball
	end
	local function bar(x,y,xx,yy,width,c)
		depth+=0.12
		local dx,dy=xx-x,y-yy
		piece("Part",c,Vector3.new(math.sqrt(dx*dx+dy*dy),width,0.08),CFrame.new((x+xx)/2,-(y+yy)/2,depth)*CFrame.Angles(0,0,math.atan2(dy,dx)))
	end
	local function triangle(a,b,c,color)
		local ab,ac,bc=b-a,c-a,c-b
		if ab.Magnitude>ac.Magnitude and ab.Magnitude>bc.Magnitude then a,c=c,a
		elseif ac.Magnitude>bc.Magnitude then a,b=b,a end
		ab,ac,bc=b-a,c-a,c-b
		local right=ac:Cross(ab).Unit
		local back=bc.Unit
		local up=bc:Cross(right).Unit
		local h=math.abs(ab:Dot(up))
		for _,item in {{b,ab,right,back},{c,ac,-right,-back}} do
			local width=math.abs(item[2]:Dot(back))
			if width>0.005 then
				piece("WedgePart",color,Vector3.new(0.08,h,width),CFrame.fromMatrix((a+item[1])/2,item[3],up,item[4]))
			end
		end
	end
	local function poly(color,coords)
		depth+=0.12
		local vertices={}
		for i=1,#coords,2 do table.insert(vertices,Vector3.new(coords[i],-coords[i+1],depth)) end
		local cross=Vector3.zAxis
		local area=0
		for i,a in vertices do area+=a:Cross(vertices[i%#vertices+1]):Dot(cross) end
		local sign=math.sign(area)
		while #vertices>=3 do
			local clipped=false
			for i,b in vertices do
				local a,c=vertices[(i-2)%#vertices+1],vertices[i%#vertices+1]
				if (b-a):Cross(c-b).Z*sign<=0.001 then continue end
				local clear=true
				for _,p in vertices do
					if p~=a and p~=b and p~=c and (b-a):Cross(p-a).Z*sign>=0 and (c-b):Cross(p-b).Z*sign>=0 and (a-c):Cross(p-c).Z*sign>=0 then clear=false break end
				end
				if clear then triangle(a,b,c,color) table.remove(vertices,i) clipped=true break end
			end
			if not clipped then break end
		end
	end
	draw(id,poly,oval,bar)
	frame.Parent=parent
	return true
end
return Logos