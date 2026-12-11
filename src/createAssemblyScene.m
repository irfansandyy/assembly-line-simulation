function scene = createAssemblyScene(world, capacity, automaticOperators)
%CREATEASSEMBLYSCENE Build the assembly line from native sim3d actors.
arguments
    world (1,1) sim3d.World
    capacity (1,6) double {mustBeInteger,mustBePositive}
    automaticOperators (1,1) double {mustBeMember(automaticOperators,[1 2])}
end

ink = [0.045 0.082 0.11];
steel = [0.17 0.26 0.32];
zinc = [0.44 0.57 0.63];
white = [0.82 0.88 0.89];
teal = [0.03 0.53 0.47];
cyan = [0.20 0.84 0.73];
gold = [0.89 0.53 0.10];
linen = [0.75 0.78 0.74];
cardboard = [0.59 0.34 0.13];
parts = zeros(0,9);

stationX = ((1:6)-3.5)*4.5;
rackX = stationX - 2.23;
workY = 0.08;
workZ = 0.995;
scene.capacity = capacity;
scene.stationPositions = [stationX(:),repmat([workY workZ],6,1)];
scene.rackPositions = cell(1,6);
scene.shippingPosition = [14.48 workY 0.83];
scene.lamps = cell(1,6);
scene.tools = cell(1,6);
scene.toolRest = zeros(6,3);
scene.workers = cell(1,6);
scene.workerRest = zeros(6,3);
scene.sharedOperator = [];
scene.sharedHome = [mean(stationX(4:5)) -2.0 0.07];
scene.statusColors = [0.08 0.90 0.48; 1.65 0.45 0.04; 0.33 0.41 0.50; ...
    1.50 0.08 0.11; 0.85 0.25 1.15; 0.10 0.42 1.15; 0.10 0.87 1.05; ...
    0.58 0.86 0.13; 0.98 0.66 0.12];

box([0 0 -0.26],[170 155 0.16],[0.14 0.21 0.25]);
box([0 0 -0.075],[31.3 7.3 0.25],ink);
box([0 0 0.044],[31.15 7.15 0.032],[0.34 0.43 0.47]);
for x = -14:14
    box([x 0 0.061],[0.016 7.1 0.005],steel);
end
for y = -3:3
    box([0 y 0.062],[31 0.016 0.005],steel);
end
for y = [-3.43 3.43]
    box([0 y 0.068],[30.98 0.075 0.012],gold);
end
for x = -14.8:0.55:14.8
    box([x -2.97 0.067],[0.30 0.035 0.010],linen);
end
finish("FactoryPlatform");

box([0.31 workY 0.68],[29.55 0.68 0.18],steel);
for x = -14.2:0.24:14.8
    box([x workY 0.785],[0.115 0.57 0.055],zinc);
end
for y = workY + [-0.36 0.36]
    box([0.31 y 0.775],[29.55 0.065 0.11],ink);
end
for x = -14:2.25:15
    box([x workY 0.365],[0.14 0.46 0.62],steel);
end
finish("RollerTransferLane");

stationNames = ["PREP","BUILD","TOOLS","PRESS","TEST","PACK"];
for s = 1:6
    x = stationX(s);
    accent = teal;
    if s == 4
        accent = gold;
    elseif s == 5
        accent = [0.20 0.44 0.78];
    elseif s == 6
        accent = cardboard;
    end
    box([x -0.26 0.071],[2.06 3.1 0.027],steel);
    box([x 1.98 0.078],[2.10 1.20 0.028],ink);
    box([x 1.42 0.097],[2.1 0.08 0.014],accent);
    label("S"+s,x,1.84,0.099,0.070,white);
    label(stationNames(s),x,2.25,0.099,0.038,white);
    if ismember(s,[4 5])
        machine(s,x,accent);
    else
        bench(s,x,accent);
    end
    box([x+0.86 0.69 1.26],[0.075 0.075 0.88],steel);
    box([x+0.86 0.69 1.715],[0.245 0.245 0.11],ink);
    finish("Station"+s);
    scene.lamps{s} = primitive("Status"+s,"cylinder", ...
        [x+0.86 0.69 1.87],[0.235 0.235 0.22],scene.statusColors(3,:));
    scene.toolRest(s,:) = [x workY 1.35];
    toolSize = [0.16 0.21 0.32];
    if s == 4
        scene.toolRest(s,3) = 1.51;
        toolSize = [0.38 0.31 0.33];
    elseif s == 5
        scene.toolRest(s,3) = 1.54;
        toolSize = [0.44 0.37 0.14];
    end
    scene.tools{s} = primitive("Tool"+s,"box",scene.toolRest(s,:),toolSize,accent);
    scene.rackPositions{s} = rack(s,rackX(s),capacity(s));
    finish("Rack"+s);
end

workerStations = [1 2 3 6];
if automaticOperators == 2
    workerStations = 1:6;
end
for s = workerStations
    scene.workerRest(s,:) = [stationX(s) -1.50 0.07];
    scene.workers{s} = worker("Operator"+s,scene.workerRest(s,:));
end
if automaticOperators == 1
    box([scene.sharedHome(1) -2.02 0.079],[6.1 0.50 0.025],gold);
    label("S4 S5",scene.sharedHome(1),-2.02,0.097,0.045,ink);
    finish("SharedOperatorAisle");
    scene.sharedOperator = worker("SharedOperator",scene.sharedHome);
end

box([14.75 workY 0.38],[0.88 1.17 0.69],steel);
box([14.75 workY 0.755],[0.91 1.21 0.08],zinc);
for y = [-0.52 0.68]
    box([14.84 y 1.13],[0.14 0.10 0.75],teal);
end
box([14.84 workY 1.54],[0.14 1.30 0.14],teal);
box([14.63 1.95 0.08],[1.52 0.78 0.035],ink);
label("OUT",14.63,1.95,0.106,0.050,white);
finish("Shipping");

scene.products = cell(1,sum(capacity)+7);
for k = 1:numel(scene.products)
    box([0 0 0.04],[0.35 0.32 0.08],ink);
    box([0 0 0.125],[0.29 0.255 0.13],teal);
    box([0 -0.015 0.21],[0.26 0.17 0.049],cyan);
    box([0 0.125 0.13],[0.20 0.035 0.071],zinc);
    for pin = [-0.072 0 0.072]
        box([pin 0.148 0.131],[0.033 0.028 0.027],gold);
    end
    scene.products{k} = finish("Gizmo"+k,"Movable");
    scene.products{k}.Hidden = true;
end
scene.overview = viewpoint("AssemblyOverview",[4.1 18.8 12.1],[0 0 0.45]);
scene.closeView = viewpoint("AssemblyClose",[5.4 11.5 7.2],[4.3 0 0.95]);
setView(world,scene.overview);

    function box(center,dimensions,color)
        parts(end+1,:) = [center dimensions color];
    end

    function actor = finish(name,mobility)
        if nargin < 2
            mobility = "Static";
        end
        actor = meshActor(world,name,parts,mobility);
        parts = zeros(0,9);
    end

    function actor = primitive(name,type,position,dimensions,color)
        actor = sim3d.Actor(ActorName=name,Mobility="Movable");
        createShape(actor,type,dimensions);
        actor.Translation = position;
        actor.Color = color;
        actor.Shininess = 0.20;
        actor.Metallic = 0.10;
        add(world,actor);
    end

    function view = viewpoint(name,position,target)
        ray = target-position;
        angle = [0 atan2(ray(3),hypot(ray(1),ray(2))) atan2(ray(2),ray(1))];
        view = createViewpoint(world,Name=name,Translation=position,Rotation=angle);
    end

    function bench(s,x,accent)
        for leg = [-0.68 0.68]
            box([x+leg -0.25 0.46],[0.12 0.91 0.79],steel);
        end
        box([x -0.19 0.88],[1.70 1.41 0.16],white);
        box([x -0.67 1.13],[1.70 0.085 0.45],accent);
        box([x workY 0.976],[0.44 0.43 0.04],steel);
        switch s
            case 1
                bin(x-0.56,-0.24,"A",gold);
                bin(x+0.54,-0.24,"B",zinc);
            case 2
                bin(x-0.54,-0.24,"C",teal);
                bin(x+0.54,-0.24,"D",gold);
                box([x -0.55 1.43],[0.79 0.12 0.11],white);
            case 3
                bin(x-0.55,-0.24,"E",gold);
                box([x+0.48 -0.22 1.10],[0.18 0.18 0.23],steel);
                box([x+0.48 -0.22 1.28],[0.40 0.19 0.12],teal);
            case 6
                bin(x-0.55,-0.24,"F",cardboard);
                box([x+0.52 -0.22 1.14],[0.43 0.38 0.36],cardboard);
                box([x+0.52 -0.22 1.325],[0.10 0.38 0.02],linen);
        end
    end

    function bin(x,y,letter,color)
        box([x y 1.03],[0.35 0.31 0.17],color);
        box([x y 1.12],[0.28 0.23 0.038],steel);
        label(letter,x,y,1.142,0.034,white);
    end

    function machine(s,x,accent)
        box([x -0.09 0.46],[1.72 1.52 0.79],steel);
        box([x -0.09 0.885],[1.77 1.50 0.12],white);
        box([x -0.65 1.41],[1.70 0.18 0.99],steel);
        for column = [-0.72 0.72]
            box([x+column -0.22 1.40],[0.17 0.98 0.94],accent);
        end
        if s == 4
            box([x -0.16 1.91],[1.69 1.13 0.22],gold);
            box([x -0.45 2.075],[0.66 0.43 0.13],ink);
            box([x workY 1.68],[0.18 0.14 0.35],zinc);
        else
            box([x -0.18 1.83],[1.73 1.12 0.16],accent);
            box([x -0.38 1.99],[0.72 0.36 0.20],ink);
            box([x -0.19 1.99],[0.59 0.018 0.14],cyan);
            for lead = [-0.2 0 0.2]
                box([x+lead -0.10 1.65],[0.06 0.09 0.20],zinc);
            end
        end
        box([x+0.61 0.48 1.33],[0.26 0.08 0.31],ink);
        box([x+0.61 0.527 1.37],[0.17 0.016 0.14],cyan);
    end

    function slots = rack(s,x,count)
        box([x workY 0.68],[1.35 1.30 0.20],steel);
        for side = [-0.64 0.64]
            box([x+side workY 0.71],[0.055 1.30 0.28],ink);
        end
        slots = zeros(count,3);
        rackOffsets = [0.29 0.30; -0.29 0.30; 0.29 -0.30; -0.29 -0.30];
        for slot = 1:count
            level = floor((slot-1)/size(rackOffsets,1));
            xy = [x workY]+rackOffsets(mod(slot-1,size(rackOffsets,1))+1,:);
            lift = 0.31*level;
            box([xy 0.802+lift],[0.48 0.47 0.056],zinc);
            box([xy+[0 0.21] 0.833+lift],[0.45 0.04 0.020],teal);
            slots(slot,:) = [xy 0.837+lift];
        end
        if count > 4
            height = 0.31*floor((count-1)/4);
            for side = [-0.58 0.58]
                box([x+side workY+0.58 0.83+height/2],[0.07 0.07 height+0.08],steel);
            end
        end
        box([x 1.15 0.073],[1.22 0.59 0.03],ink);
        label("R"+s,x,1.15,0.094,0.047,white);
    end

    function actor = worker(name,position)
        clothing = [0.91 0.36 0.06];
        skin = [0.62 0.40 0.29];
        for side = [-1 1]
            box([side*0.11 0 0.35],[0.145 0.18 0.65],ink);
            box([side*0.11 0.035 0.075],[0.17 0.29 0.12],steel);
            box([side*0.22 0.033 0.86],[0.13 0.20 0.35],clothing);
            box([side*0.22 0.145 0.73],[0.12 0.20 0.13],skin);
        end
        box([0 0 0.87],[0.36 0.24 0.48],clothing);
        box([0 0.127 0.92],[0.34 0.017 0.065],linen);
        box([0 0 1.16],[0.19 0.20 0.21],skin);
        box([0 0.01 1.29],[0.25 0.30 0.077],gold);
        box([0 -0.025 1.342],[0.20 0.21 0.062],gold);
        actor = finish(name,"Movable");
        actor.Translation = position;
    end

    function label(word,x,y,z,pixel,color)
        word = char(word);
        for letter = 1:numel(word)
            pixels = glyph(word(letter));
            [rows,columns] = find(pixels);
            xLetter = x + (letter-(numel(word)+1)/2)*6*pixel;
            for p = 1:numel(rows)
                center = [xLetter+(columns(p)-3)*pixel y+(rows(p)-4)*pixel z];
                box(center,[pixel pixel 0.012],color);
            end
        end
    end
end

function actor = meshActor(world,name,parts,mobility)
corners = [-1 -1 -1; 1 -1 -1; 1 1 -1; -1 1 -1; ...
    -1 -1 1; 1 -1 1; 1 1 1; -1 1 1];
quads = [1 2 3 4; 1 5 6 2; 2 6 7 3; 3 7 8 4; 4 8 5 1; 5 8 7 6];
directions = [0 0 -1; 0 -1 0; 1 0 0; 0 1 0; -1 0 0; 0 0 1];
vertexOrder = reshape(quads.',[],1);
localFaces = repmat([0 1 2; 0 2 3],6,1) + repelem((0:4:20).',2);
count = size(parts,1);
vertices = zeros(count*24,3);
faces = zeros(count*12,3);
for p = 1:count
    vertices((1:24)+24*(p-1),:) = corners(vertexOrder,:) .* (parts(p,4:6)/2) + parts(p,1:3);
    faces((1:12)+12*(p-1),:) = localFaces+24*(p-1);
end
normals = repmat(repelem(directions,4,1),count,1);
colors = repelem(parts(:,7:9),24,1);
actor = sim3d.Actor(ActorName=name,Mobility=mobility);
createMesh(actor,vertices,normals,faces,[],colors);
actor.VertexBlend = 1;
actor.Shininess = 0.13;
actor.Metallic = 0.04;
add(world,actor);
end

function mask = glyph(letter)
letters = '0123456789ABCDEFIKLOPRSTU';
patterns = [14 17 19 21 25 17 14; 4 12 4 4 4 4 14; 14 17 1 2 4 8 31; ...
    30 1 1 14 1 1 30; 2 6 10 18 31 2 2; 31 16 16 30 1 1 30; ...
    14 16 16 30 17 17 14; 31 1 2 4 8 8 8; 14 17 17 14 17 17 14; ...
    14 17 17 15 1 1 14; 14 17 17 31 17 17 17; 30 17 17 30 17 17 30; ...
    14 17 16 16 16 17 14; 30 17 17 17 17 17 30; 31 16 16 30 16 16 31; ...
    31 16 16 30 16 16 16; 14 4 4 4 4 4 14; 17 18 20 24 20 18 17; ...
    16 16 16 16 16 16 31; 14 17 17 17 17 17 14; 30 17 17 30 16 16 16; ...
    30 17 17 30 20 18 17; 15 16 16 14 1 1 30; 31 4 4 4 4 4 4; ...
    17 17 17 17 17 17 14];
index = find(letters == letter,1);
mask = false(7,5);
if ~isempty(index)
    mask = dec2bin(patterns(index,:),5) == '1';
end
end
