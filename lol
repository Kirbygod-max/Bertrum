<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
    <title>Cyber-Robot: Pure Red Edition</title>
    <style>
        :root { --neon: #ffffff; --bg: #000000; --danger: #ff0000; }
        body, html {
            margin: 0; padding: 0; width: 100%; height: 100%;
            overflow: hidden; background: var(--bg); color: #fff;
            font-family: 'Courier New', monospace; touch-action: none;
        }
        canvas { display: block; cursor: crosshair; }
        #ui {
            position: absolute; top: 5%; width: 100%; text-align: center;
            pointer-events: none; text-shadow: 0 0 10px #fff;
            z-index: 5;
        }
        #controls-hint {
            position: absolute; bottom: 5%; left: 5%; font-size: 12px; opacity: 0.5;
            letter-spacing: 1px;
        }
        #speed-tag { position: absolute; top: 5%; right: 5%; font-size: 14px; opacity: 0.6; }
        #danger-alert {
            position: absolute; top: 15%; width: 100%; text-align: center;
            color: var(--danger); font-weight: bold; letter-spacing: 4px;
            display: none; animation: blink 0.3s infinite; z-index: 5;
        }
        @keyframes blink { 0% { opacity: 1; } 50% { opacity: 0.2; } 100% { opacity: 1; } }
       
        #gameOver {
            position: absolute; top: 0; left: 0; width: 100%; height: 100%;
            background: rgba(0,0,0,0.98); display: none; flex-direction: column;
            align-items: center; justify-content: center; text-align: center; z-index: 10;
        }
        .score-box { font-size: 48px; letter-spacing: 8px; font-weight: 900; }
        .stats { font-size: 18px; opacity: 0.7; margin: 10px; }
        .btn {
            border: 2px solid #fff; padding: 15px 40px; background: none;
            color: #fff; cursor: pointer; font-family: inherit; font-weight: bold;
            transition: 0.3s; margin-top: 20px; text-transform: uppercase;
        }
        .btn:hover { background: #fff; color: #000; box-shadow: 0 0 20px #fff; }
        .danger-ui { color: var(--danger) !important; text-shadow: 0 0 20px var(--danger) !important; }
    </style>
</head>
<body>

<div id="ui">
    <div class="score-box" id="score">0000</div>
    <div class="stats" id="bestDisplay">BEST: 0000 | CHIPS: 0</div>
    <div id="speed-tag">VELOCITY: 7.5</div>
</div>

<div id="danger-alert">CRITICAL: POWER LOW</div>

<div id="gameOver">
    <h1 id="deathMessage" style="letter-spacing:12px; margin-bottom:0;">SYSTEM SHUTDOWN</h1>
    <div id="finalStats" class="stats" style="font-size: 24px;"></div>
    <button class="btn" onclick="resetGame()">RE-INITIALIZE (R)</button>
</div>

<canvas id="gameCanvas"></canvas>

<script>
    const canvas = document.getElementById('gameCanvas');
    const ctx = canvas.getContext('2d');
   
    let width, height, groundY, ceilingY, scale;
    let score = 0, chips = 0, bestScore = localStorage.getItem('robotBest') || 0;
    let gameActive = true, speed = 7.5, frame = 0, gravityDir = 1, shake = 0;
    let lastSpeedMilestone = 0;

    const robot = { x: 100, y: 0, w: 40, h: 40, vy: 0, onGround: false, jumpTimer: 0, pressing: false, landScale: 1 };
    let obstacles = [], particles = [], collectibles = [], portals = [];

    function resize() {
        width = window.innerWidth; height = window.innerHeight;
        canvas.width = width; canvas.height = height;
        groundY = height * 0.75; ceilingY = height * 0.25;
        scale = Math.min(width, height) / 500;
    }
    window.addEventListener('resize', resize); resize();

    function resetGame() {
        if(score > bestScore) { bestScore = score; localStorage.setItem('robotBest', score); }
        score = 0; chips = 0; frame = 0; speed = 7.5; gravityDir = 1; lastSpeedMilestone = 0;
        obstacles = []; portals = []; collectibles = []; particles = [];
        robot.y = groundY - 60*scale; robot.vy = 0;
        document.getElementById('ui').classList.remove('danger-ui');
        document.getElementById('danger-alert').style.display = 'none';
        gameActive = true; document.getElementById('gameOver').style.display = 'none';
    }

    const inputStart = (e) => {
        if (e.code === 'Space' || e.code === 'ArrowUp' || e.code === 'KeyW' || e.type === 'mousedown') {
            if (!gameActive) { if(e.code === 'KeyR' || e.code === 'Space') resetGame(); return; }
            robot.pressing = true;
        }
    };
    const inputEnd = (e) => {
        if (e.code === 'Space' || e.code === 'ArrowUp' || e.code === 'KeyW' || e.type === 'mouseup') {
            robot.pressing = false;
        }
    };

    window.addEventListener('keydown', inputStart); window.addEventListener('keyup', inputEnd);
    window.addEventListener('mousedown', inputStart); window.addEventListener('mouseup', inputEnd);
    window.addEventListener('touchstart', (e) => { if(e.cancelable) e.preventDefault(); robot.pressing = true; }, {passive:false});
    window.addEventListener('touchend', () => robot.pressing = false);

    function createPart(x, y, isLand = false, color = "#fff") {
        const count = isLand ? 12 : 1;
        for(let i=0; i<count; i++) {
            particles.push({ x, y, vx: (Math.random()-0.5)*(isLand?8:3), vy: (Math.random()-0.5)*(isLand?4:2), life: 1, decay: 0.02, color: color });
        }
    }

    function spawn() {
        const x = width + 100, s = scale;
        const r = Math.random();
        const isDanger = speed >= 12;
        if (r < 0.08) portals.push({ x, y: (groundY + ceilingY)/2 - 35*s, w: 30*s, h: 70*s });
        else if (r < (isDanger ? 0.35 : 0.18)) collectibles.push({ x, y: (Math.random() > 0.5 ? groundY - 140*s : ceilingY + 110*s), w: 20*s, h: 20*s });
        else {
            const h = (Math.random() * 50 + 40) * s;
            const onCeiling = Math.random() > 0.5;
            obstacles.push({ x, type: Math.random() > 0.4 ? 'spike' : 'block', w: 60*s, h, y: (onCeiling ? ceilingY + h : groundY), onCeiling });
        }
    }

    function update() {
        if(!gameActive) return;
        frame++;
        if(frame % 4 === 0) score++;
        if (score > 0 && score % 500 === 0 && score !== lastSpeedMilestone) { speed += 0.8; lastSpeedMilestone = score; shake = 12; }

        const isDanger = speed >= 12;
        const ui = document.getElementById('ui');
        const alert = document.getElementById('danger-alert');
        if (isDanger) { ui.classList.add('danger-ui'); alert.style.display = 'block'; }
       
        document.getElementById('score').innerText = String(score).padStart(4, '0');
        document.getElementById('speed-tag').innerText = `VELOCITY: ${speed.toFixed(1)}`;

        if(robot.pressing) {
            if(robot.onGround) { robot.vy = -8.5 * gravityDir; robot.onGround = false; robot.jumpTimer = 1; }
            else if(robot.jumpTimer < 20) { robot.vy -= 0.95 * gravityDir; robot.jumpTimer++; }
        }
        robot.vy += 0.9 * gravityDir; robot.y += robot.vy;

        let curLandY = gravityDir > 0 ? groundY : ceilingY;
        let rSize = 40 * scale, legSize = 12 * scale, rH = rSize + legSize;

        obstacles.forEach(o => {
            o.x -= speed;
            if (o.type === 'block') {
                if (robot.x + 35*scale > o.x && robot.x + 5*scale < o.x + o.w) {
                    if (gravityDir > 0) { if (robot.y + rH <= o.y - o.h + 20 && robot.y + rH + robot.vy >= o.y - o.h) curLandY = Math.min(curLandY, o.y - o.h); else if (robot.y < o.y && robot.y + rH > o.y - o.h + 5) gameActive = false; }
                    else { if (robot.y >= o.y - 20 && robot.y + robot.vy <= o.y) curLandY = Math.max(curLandY, o.y); else if (robot.y + rH > o.y - o.h && robot.y < o.y - 5) gameActive = false; }
                }
            } else if (o.type === 'spike') {
                if (robot.x + 5*scale < o.x + o.w*0.7 && robot.x + 35*scale > o.x + o.w*0.3) {
                    if (o.onCeiling ? (robot.y < o.y && robot.y + rH > o.y - o.h) : (robot.y + rH > o.y - o.h*0.8)) gameActive = false;
                }
            }
        });

        if (gravityDir > 0) { if (robot.y + rH >= curLandY) { robot.y = curLandY - rH; robot.vy = 0; if(!robot.onGround) { createPart(robot.x+20*scale, curLandY, true, isDanger?"#f00":"#fff"); shake=4; robot.landScale=0.5; } robot.onGround = true; } else robot.onGround = false; }
        else { if (robot.y <= curLandY) { robot.y = curLandY; robot.vy = 0; if(!robot.onGround) { createPart(robot.x+20*scale, curLandY, true, isDanger?"#f00":"#fff"); shake=4; robot.landScale=0.5; } robot.onGround = true; } else robot.onGround = false; }
        robot.landScale += (1 - robot.landScale) * 0.2;

        [portals, collectibles].forEach(list => {
            for(let i = list.length-1; i>=0; i--) {
                let o = list[i]; o.x -= speed;
                if(Math.abs(robot.x - o.x) < 45*scale && Math.abs(robot.y - o.y) < 65*scale) {
                    if(list === portals) { gravityDir *= -1; list.splice(i, 1); shake = 10; robot.onGround = false; }
                    else { chips++; score += 150; list.splice(i,1); }
                }
                if(o.x < -50 && list === collectibles && isDanger) { gameActive = false; document.getElementById('deathMessage').innerText = "POWER DEPLETED"; }
                if(o.x < -100) list.splice(i, 1);
            }
        });

        if(!gameActive) { document.getElementById('gameOver').style.display = 'flex'; document.getElementById('finalStats').innerText = `SCORE: ${score}`; }
        if(frame % Math.floor(Math.max(20, 500/speed)) === 0) spawn();
        shake *= 0.9;
        particles.forEach((p, i) => { p.x += p.vx - speed*0.3; p.y += p.vy; p.life -= p.decay; if(p.life <= 0) particles.splice(i,1); });
    }

    function draw() {
        ctx.setTransform(1,0,0,1,0,0);
        ctx.fillStyle = "#000"; ctx.fillRect(0,0,width,height);
        if(shake > 0.5) ctx.translate((Math.random()-0.5)*shake, (Math.random()-0.5)*shake);

        const s = scale, isDanger = speed >= 12;
        const theme = isDanger ? "#ff0000" : "#ffffff";

        // Grid
        ctx.strokeStyle = isDanger ? "rgba(255, 0, 0, 0.3)" : "rgba(255, 255, 255, 0.08)";
        for(let i=0; i<width; i+=60*s) { ctx.beginPath(); ctx.moveTo(i - (frame*speed)% (60*s), 0); ctx.lineTo(i - (frame*speed)% (60*s), height); ctx.stroke(); }

        // Environment
        ctx.strokeStyle = theme; ctx.lineWidth = 5*s; ctx.shadowBlur = 15; ctx.shadowColor = theme;
        ctx.beginPath(); ctx.moveTo(0, groundY); ctx.lineTo(width, groundY); ctx.stroke();
        ctx.beginPath(); ctx.moveTo(0, ceilingY); ctx.lineTo(width, ceilingY); ctx.stroke();

        obstacles.forEach(o => { ctx.shadowBlur = 10; ctx.fillStyle = "#fff"; ctx.strokeStyle = "#fff"; ctx.shadowColor = "#fff"; if(o.type === 'spike') { ctx.beginPath(); if(!o.onCeiling) { ctx.moveTo(o.x, o.y); ctx.lineTo(o.x + o.w/2, o.y - o.h); ctx.lineTo(o.x + o.w, o.y); } else { ctx.moveTo(o.x, o.y - o.h); ctx.lineTo(o.x + o.w/2, o.y); ctx.lineTo(o.x + o.w, o.y - o.h); } ctx.fill(); } else { ctx.strokeRect(o.x, o.y-o.h, o.w, o.h); ctx.fillRect(o.x+5*s, o.y-o.h+5*s, o.w-10*s, o.h-10*s); } });

        portals.forEach(p => { ctx.shadowBlur = 15; ctx.strokeStyle = "#fff"; ctx.shadowColor = "#fff"; ctx.setLineDash([5, 5]); ctx.strokeRect(p.x, p.y, p.w, p.h); ctx.setLineDash([]); });
        collectibles.forEach(c => { const col = isDanger ? "#ff0000" : "#ffffff"; ctx.shadowBlur = 20; ctx.shadowColor = col; ctx.strokeStyle = col; ctx.strokeRect(c.x, c.y, c.w, c.h); ctx.fillStyle = col; ctx.fillRect(c.x+4*s, c.y+4*s, c.w-8*s, c.h-8*s); });
        particles.forEach(p => { ctx.fillStyle = p.color || "#fff"; ctx.globalAlpha = p.life; ctx.fillRect(p.x, p.y, 4*s, 4*s); ctx.globalAlpha = 1; });

        // Robot Physics
        const rx = robot.x, ry = robot.y, rw = 40*s, rh = 40*s;
        let legH = robot.onGround ? (10*s + Math.sin(frame*speed*0.15)*4*s) : 18*s;
        legH *= robot.landScale;
        const legY = gravityDir > 0 ? ry + rh : ry - legH;
       
        // PURE RED ADJUSTMENT: LEG
        ctx.shadowBlur = isDanger ? 20 : 5;
        ctx.shadowColor = theme;
        ctx.strokeStyle = theme;
        ctx.lineWidth = 3*s;
        ctx.fillStyle = "#111"; // Darkened fill to prevent pink wash
        ctx.strokeRect(rx + 14*s, legY, 12*s, legH);
        ctx.fillRect(rx + 14*s, legY, 12*s, legH);

        // PURE RED ADJUSTMENT: BODY
        const bodyGrad = ctx.createLinearGradient(rx, ry, rx+rw, ry+rh);
        bodyGrad.addColorStop(0, '#fff'); bodyGrad.addColorStop(1, '#222');
        ctx.shadowBlur = isDanger ? 30 : 15;
        ctx.shadowColor = theme;
        ctx.strokeStyle = theme;
        ctx.strokeRect(rx, ry, rw, rh);
        ctx.fillStyle = bodyGrad;
        ctx.fillRect(rx, ry, rw, rh);
       
        // PURE RED ADJUSTMENT: EYE
        ctx.fillStyle = theme;
        ctx.shadowBlur = isDanger ? 35 : 10;
        ctx.fillRect(rx+rw-12*s, ry+(gravityDir>0?8*s:26*s), 10*s, 6*s);

        update();
        requestAnimationFrame(draw);
    }
    draw();
</script>
</body>
</html>
