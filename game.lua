
-- title:   Geometry Snake
-- author:  Colin Oetiker
-- desc:    Snake game
-- version: 0.1
-- script:  lua

t=0
x=12
y=3

menu=1
points=0
richtung=2
gameover=false
started=false
lastRun=nil
grow=false
paused=false

record=pmem(0) or 0

-- KEY ANIMATION
keyPhase=0
keyTimer=0

keyColors={2,3,4,5,6,7,8,9}

-- HOME POSITIONS
keyX={104,128,104,128,104,128,104,128}
keyY={28,28,52,52,76,76,100,100}

-- CHOREOGRAPHY SETTINGS
SPIN_T=36
SPIN_DIR=1
MAXDELAY=7

RECT_T=75
GROUP_T=75
EXCHANGE_T=75
INDIVIDUAL_T=75

-- CRISSCROSS CLUMP POSITIONS
clumpX=120
clumpY={44,92}

clumpJX={-3,3,-2,2,-3,3,-2,2}
clumpJY={-2,-2,2,2,-2,-2,2,2}

keyDelay={0,2,4,6,1,3,5,7}

snake={
    {x=12,y=3}
}


-- FOOD GENERATION
function newfood()
    repeat
        u=math.random(1,28)
        v=math.random(1,15)
        free=true

        -- Avoid spawning food near the key formation
        for i=1,8 do
            local kx=keyX[i]/8
            local ky=keyY[i]/8

            if math.abs(u-kx)<=2 and
               math.abs(v-ky)<=2 then
                free=false
            end
        end

        -- Avoid spawning food inside the snake
        for i,part in ipairs(snake) do
            if part.x==u and part.y==v then
                free=false
            end
        end

    until free
end


-- SPRITE PIXEL READING
function sget(x,y)
    local addr=0x4000+(x//8+y//8*16)*32
    return peek4(addr*2+x%8+y%8*8)
end

-- KEY FADE EFFECT
function drawKeyFade(x,y,progress)
    for py=0,7 do
        for px=0,7 do
            local color=sget(8+px,py)

            if color~=0 and ((px+py*8)%64)<progress then
                pix(x+px,y+py,color)
            end
        end
    end
end

-- SMOOTH STEP
function ease(p)
    return p*p*(3-2*p)
end

-- ROTATE A POINT
function rotPt(ox,oy,c,s,px,py)
    return ox+px*c-py*s,oy+px*s+py*c
end

-- DRAW ROTATED KEY
function drawKey(cx,cy,ang)
    local c=math.cos(ang)
    local s=math.sin(ang)

    local ax,ay=rotPt(cx,cy,c,s,-4,-4)
    local bx,by=rotPt(cx,cy,c,s,4,-4)
    local dx,dy=rotPt(cx,cy,c,s,-4,4)
    local ex,ey=rotPt(cx,cy,c,s,4,4)

    textri(ax,ay,bx,by,dx,dy,
        8,0,16,0,8,8,false,0)

    textri(bx,by,ex,ey,dx,dy,
        16,0,16,8,8,8,false,0)
end

-- FULL RECTANGULAR CHAIN LOOP
function drawRectangleLoop(frame,direction)

    local order={1,2,4,6,8,7,5,3}

    local p=math.min(1,frame/RECT_T)
    local movement=p*8*direction

    for i=1,8 do
        local position=((i-1)+movement)%8

        local index=math.floor(position)+1
        local nextIndex=(index%8)+1
        local fraction=position-math.floor(position)

        local a=order[index]
        local b=order[nextIndex]

        local cx=(keyX[a]+4)*(1-fraction)
            +(keyX[b]+4)*fraction

        local cy=(keyY[a]+4)*(1-fraction)
            +(keyY[b]+4)*fraction

        drawKey(cx,cy,direction*p*math.pi*2)
    end
end

-- TWO GROUPS OF FOUR: CHAIN LOOPS
function drawGroupLoops(frame,direction)

    local groups={
        {1,2,4,3},
        {5,6,8,7}
    }

    local p=math.min(1,frame/GROUP_T)

    for g=1,2 do
        local order=groups[g]

        for j=1,4 do
            local position=((j-1)+p*4*direction)%4

            local index=math.floor(position)+1
            local nextIndex=(index%4)+1
            local fraction=position-math.floor(position)

            local a=order[index]
            local b=order[nextIndex]

            local cx=(keyX[a]+4)*(1-fraction)
                +(keyX[b]+4)*fraction

            local cy=(keyY[a]+4)*(1-fraction)
                +(keyY[b]+4)*fraction

            drawKey(cx,cy,direction*p*math.pi*2)
        end
    end
end

-- TOP AND BOTTOM GROUP EXCHANGE
function drawGroupExchange(frame)

    local p=math.min(1,frame/EXCHANGE_T)
    local e=ease(p)

    for i=1,8 do

        local target

        if i<=4 then
            target=i+4
        else
            target=i-4
        end

        local cx=(keyX[i]+4)*(1-e)
            +(keyX[target]+4)*e

        local cy=(keyY[i]+4)*(1-e)
            +(keyY[target]+4)*e

        drawKey(cx,cy,math.pi*e)
    end
end


-- CRISSCROSS MOVEMENT
function drawSpin(a0,frame,swapped)

    local groupOrder={
        {1,2,4,3},
        {5,6,8,7}
    }

    for g=1,2 do
        for j=1,4 do

            local i=groupOrder[g][j]

            local p=math.max(0,math.min(1,
                (frame-keyDelay[i])/GROUP_T))

            local e=ease(p)
            local curve=math.sin(p*math.pi)

            local home=i

            if swapped then
                if i<=4 then
                    home=i+4
                else
                    home=i-4
                end
            end

            local destination=groupOrder[g][5-j]

            if swapped then
                if destination<=4 then
                    destination=destination+4
                else
                    destination=destination-4
                end
            end

            local hx=keyX[home]+4
            local hy=keyY[home]+4

            local tx=keyX[destination]+4
            local ty=keyY[destination]+4

            local cx=hx+(tx-hx)*curve
            local cy=hy+(ty-hy)*curve

            drawKey(cx,cy,a0)
        end
    end
end



-- INDIVIDUAL 180 DEGREE ROTATIONS
function drawIndividualSpin(frame)

    for i=1,8 do

        local p=math.max(0,math.min(1,
            (frame-keyDelay[i])/GROUP_T))

        local angle=math.pi*(1+ease(p))

        local target=i<=4 and i+4 or i-4

        drawKey(
            keyX[target]+4,
            keyY[target]+4,
            angle
        )
    end
end


math.randomseed(1000)
u=math.random(1,28)
v=math.random(1,15)

newfood()

function TIC()

    -- DRAWING
    cls(16)
    rect(0,0,239,7,6)
    rect(0,128,239,7,6)
    rect(0,0,7,135,6)
    rect(232,0,7,135,6)

    print("Points: "..points,174,1,15)

    -- START SCREEN
    if not started then
        cls(0)

        print("GEOMETRY SNAKE",36,20,6,false,2)

        keyPhase=0
        keyTimer=0

        if lastRun~=nil then
            print("Points: "..lastRun,75,35,13)
        else
            print("Points: --",75,35,13)
        end

        if record~=nil then
            print("Record: "..record,75,47,13)
        else
            print("Record: --",75,47,13)
        end

        print("> START",90,105,6)

        if btnp(4) or keyp(50) then
            started=true
            points=0
            t=0
            x=12
            y=3
            richtung=3
            grow=false
            gameover=false
            keyPhase=0
            keyTimer=0
            snake={{x=12,y=3}}
            newfood()
        end

        return
    end

    -- GAME OVER
    if gameover then
        cls(0)

        print("GAME OVER",65,35,2,false,2)
        print("Points: "..points,95,50,13)

        if points>record then
            record=points
            pmem(0,record)
        end

        if btnp(0) or btnp(1) then
            menu=3-menu
        end

        if menu==1 then
            print("> TRY AGAIN",65,65,4)
            print("  BACK",65,85,6)
        else
            print("  TRY AGAIN",65,65,4)
            print("> BACK",65,85,6)
        end

        if btnp(4) or keyp(50) then

            if menu==1 then
                t=0
                x=12
                y=3
                richtung=3
                points=0
                keyPhase=0
                keyTimer=0
                gameover=false
                grow=false
                snake={{x=12,y=3}}
                newfood()

            elseif menu==2 then
                lastRun=points
                started=false
                gameover=false
            end
        end

        return
    end

    -- PAUSE CONTROL
    if keyp(48) then
        paused=not paused
    end

    if paused then
        print("PAUSE",90,60,13,false,2)
        return
    end

    -- DIRECTION INPUT
				if keyPhase==0 then

    			if btnp(0) and richtung~=1 then
        		richtung=0
    			elseif btnp(1) and richtung~=0 then
        		richtung=1
    			elseif btnp(2) and richtung~=3 then
        		richtung=2
    			elseif btnp(3) and richtung~=2 then
        		richtung=3
    			end

				end
    -- SNAKE MOVEMENT
				if keyPhase==0 and t%10==0 then

        -- SELF COLLISION
        for i=2,#snake do
            if snake[1].x==snake[i].x and
               snake[1].y==snake[i].y then
                gameover=true
            end
        end

        -- DIRECTION CONTROL
        if richtung==0 then
            y=y-1
        elseif richtung==1 then
            y=y+1
        elseif richtung==2 then
            x=x-1
        elseif richtung==3 then
            x=x+1
        end

        -- FOOD CHECK
        if x==u and y==v then
            grow=true
            points=points+1

            if points>=2 then
                keyPhase=1
                keyTimer=0
            else
                newfood()
            end
        end

        -- SNAKE UPDATE
        table.insert(snake,1,{x=x,y=y})

        if grow then
            grow=false
        else
            table.remove(snake)
        end

        -- WALL COLLISION
        if x<1 or x>28 or y<1 or y>15 then
            gameover=true
        end
    end

    -- DRAW SNAKE
    for i,part in ipairs(snake) do
        if i==1 then
            spr(0,part.x*8,part.y*8)
        else
            spr(5,part.x*8,part.y*8)
        end
    end

    -- FOOD
    if keyPhase==0 then
        spr(16,u*8,v*8)
    end

    -- KEY ANIMATION
    if keyPhase>0 then

        keyTimer=keyTimer+1

        -- PHASE 1: FIRST KEY
        if keyPhase==1 then

            spr(1,keyX[1],keyY[1])

            if keyTimer>=120 then
                keyPhase=2
                keyTimer=0
            end
        end

        -- PHASE 2: FADE IN SEVEN KEYS
        if keyPhase==2 then

            spr(1,keyX[1],keyY[1])

            local progress=math.min(64,keyTimer*2)

            for i=2,8 do
                drawKeyFade(keyX[i],keyY[i],progress)
            end

            if progress>=64 then
                keyPhase=3
                keyTimer=0
            end
        end

        
        
        -- PHASE 3: RECTANGLE CLOCKWISE
        if keyPhase==3 then

            drawRectangleLoop(keyTimer,1)

            if keyTimer>=RECT_T then
                keyPhase=4
                keyTimer=0
            end

        -- PHASE 4: GROUPS COUNTER-CLOCKWISE
        elseif keyPhase==4 then

            drawGroupLoops(keyTimer,-1)

            if keyTimer>=GROUP_T then
                keyPhase=5
                keyTimer=0
            end

        -- PHASE 5: RECTANGLE COUNTER-CLOCKWISE
        elseif keyPhase==5 then

            drawRectangleLoop(keyTimer,-1)

            if keyTimer>=RECT_T then
                keyPhase=6
                keyTimer=0
            end

        -- PHASE 6: GROUPS CLOCKWISE
        elseif keyPhase==6 then

            drawGroupLoops(keyTimer,1)

            if keyTimer>=GROUP_T then
                keyPhase=7
                keyTimer=0
            end

        -- PHASE 7: RECTANGLE CLOCKWISE AGAIN
        elseif keyPhase==7 then

            drawRectangleLoop(keyTimer,1)

            if keyTimer>=RECT_T then
                keyPhase=8
                keyTimer=0
            end

        -- PHASE 8: GROUPS COUNTER-CLOCKWISE AGAIN
        elseif keyPhase==8 then

            drawGroupLoops(keyTimer,-1)

            if keyTimer>=GROUP_T then
                keyPhase=9
                keyTimer=0
            end

        -- PHASE 9: TOP AND BOTTOM EXCHANGE
        elseif keyPhase==9 then

            drawGroupExchange(keyTimer)

            if keyTimer>=EXCHANGE_T then
                keyPhase=10
                keyTimer=0
            end

        -- PHASE 10: CRISSCROSS
        elseif keyPhase==10 then

            drawSpin(math.pi,keyTimer,true)

            if keyTimer>=GROUP_T+MAXDELAY then
                keyPhase=11
                keyTimer=0
            end

        -- PHASE 11: INDIVIDUAL ROTATIONS
        elseif keyPhase==11 then

            drawIndividualSpin(keyTimer)

            if keyTimer>=GROUP_T+MAXDELAY then
                keyPhase=12
                keyTimer=0
            end

        -- PHASE 12: FINAL FORMATION
								elseif keyPhase==12 then

    							for i=1,8 do
        						local target=i<=4 and i+4 or i-4

        									drawKey(
            								keyX[target]+4,
            								keyY[target]+4,
            								2*math.pi
       									 )
    							end
    				end
					end
    t=t+1
end

-- <TILES>
-- 000:fffffffff444444ff4b44b4ff444444ff4bbbb4ff4bbbb4ff444444fffffffff
-- 001:0000000004400000422400002002444420022222244200200220000000000000
-- 005:fffffffff444444ff4bbbb4ff4bbbb4ff4bbbb4ff4bbbb4ff444444fffffffff
-- 016:00dddd000deeeed0deeeeedddeeddddddeeddddddeeeeedd0deeeed000dddd00
-- </TILES>

-- <WAVES>
-- 000:00000000ffffffff00000000ffffffff
-- 001:0123456789abcdeffedcba9876543210
-- 003:00012489bcdeefffffeecb9864311000
-- 004:789abbbbbbba98755432211112234567
-- 005:f7f73ea7e707f5c7fec76e07e707f767
-- 006:d569dea76dcb7cc759c959c8f759aec5
-- </WAVES>

-- <SFX>
-- 000:0300030003000300030003000300130013001300230023003300430053006300730083009300a300b300c300e300f300f300f300f300f300f300f300105000000000
-- 001:040014001400240024004400440024004400440044005400440074007400840074008400940094009400b400b400c400c400c400d400d400d400e400304000000000
-- 002:8500c500b500f500e500f500f500f500f500f500f500f500f500f500f500f500f500f500f500f500f500f500f500f500f500f500f500f500f500f500505000000000
-- 003:c000d000d000e000d000d000c000d000c000d000d000d000d000d000c000d000d000d000d000d000d000d000c000d000c000d000c000d000c000d000306000000000
-- 062:0300030003000300030003000300030003001300130023002300230033003300430053005300630073007300830093009300a300b300b300c300d300004000000000
-- 063:0100010001002100110021004100510041006100610091008100a1009100a100a100b100c100d100d100d100e100e100e100e100e100e100e100f100004000000000
-- </SFX>

-- <PATTERNS>
-- 000:b00002000010000000000000000000000010b00002000010000010000010000000000000b00002000000000000000000b00002000010000000000010000000000000000000000000b00002000010000000b00002000000000000b00002000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
-- 001:b00036000010000000000000000000000030a00036000000000000000010000000000000800036000010000010000000000000000010000000000000000000000000000000000000b00036000000a00036000010000030000010a00036000010000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
-- 002:800018000010a00018000010b00018000010800018000010a00018000010d00018000010800018000010a00018000010b00018000010800018000010a00018000010f00018000010800018000010a00018000010b00018000010000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
-- 003:90002a00002090002a00002090002a00000090002a00000090002a00003090002a00000090002a00002090002a90002a90002a00000090002a00000090002a00000090002a00000090002a00001090002a00001090002a90002a90002a90002a000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
-- </PATTERNS>

-- <TRACKS>
-- 000:1c0201000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000200
-- </TRACKS>

-- <PALETTE>
-- 000:1a1c2c5d275db13e53ef7d57ffcd75a7f07038b76425717929366f3b5dc941a6f673eff7f4f4f494b0c2566c86333c57
-- </PALETTE>

