function updateAssemblyScene(scene, snapshot, displayTime, nextSnapshot, nextTime, eventTime)
%UPDATEASSEMBLYSCENE Apply a simulation snapshot and animate visual handoffs.
% The optional next event gives the start and end of the displayed pose
% change. Interpolation does not change the simulation or its event times.
arguments
    scene (1,1) struct
    snapshot (1,:) double
    displayTime (1,1) double
    nextSnapshot (1,:) double = []
    nextTime (1,1) double = Inf
    eventTime (1,1) double = -Inf
end

if numel(snapshot) < 28 || any(~ismember(snapshot(8:13),1:9))
    error("AssemblyScene:Snapshot","The assembly snapshot does not contain six valid station states.");
end

progress = 0;
if numel(nextSnapshot) >= 28 && isfinite(nextTime)
    startTime = max(eventTime,nextTime-4.0);
    if nextTime > startTime
        progress = min(1,max(0,(displayTime-startTime)/(nextTime-startTime)));
    end
end
blend = progress*progress*(3-2*progress);
status = snapshot(8:13);
for s = 1:6
    scene.lamps{s}.Color = scene.statusColors(status(s),:);
    movement = 0;
    if status(s) == 1
        movement = (1-cos(2*pi*displayTime/6+s))/2;
    end
    travel = 0.065;
    if s == 4
        travel = 0.20;
    elseif s == 5
        travel = 0.14;
    end
    scene.tools{s}.Translation = scene.toolRest(s,:) - [0 0 travel*movement];
    if ~isempty(scene.workers{s})
        gesture = ismember(status(s),[1 4 7 8 9]);
        scene.workers{s}.Rotation = [0 0 0.11*gesture*sin(2*pi*displayTime/8+s)];
    end
end
if ~isempty(scene.sharedOperator)
    operatorPosition = sharedPosition(scene,status);
    if progress > 0
        target = sharedPosition(scene,nextSnapshot(8:13));
        operatorPosition = operatorPosition + blend*(target-operatorPosition);
    end
    scene.sharedOperator.Translation = operatorPosition;
end

[positions, ids, station, rack, slot] = visibleProducts(scene,snapshot);
if progress > 0
    [destinations, nextIds, nextStation, nextRack, nextSlot] = visibleProducts(scene,nextSnapshot);
    target = positions;
    exactRacks = numel(snapshot) >= 100 && numel(nextSnapshot) >= 100;
    if exactRacks
        [found,where] = ismember(ids,nextIds);
        target(found,:) = destinations(where(found),:);
    else
        target = legacyTargets(target,ids,station,rack,slot,destinations, ...
            nextIds,nextStation,nextRack,nextSlot);
    end
    shipping = station == 6;
    if nextSnapshot(1) > snapshot(1) && any(shipping)
        target(shipping,:) = scene.shippingPosition;
    end
    firstProduct = nextSnapshot(22);
    if firstProduct > 0 && ~ismember(firstProduct,ids)
        positions(end+1,:) = scene.rackPositions{1}(1,:);
        target(end+1,:) = scene.stationPositions(1,:);
    end
    moving = any(target ~= positions,2);
    positions = positions + blend*(target-positions);
    positions(:,3) = positions(:,3) + 0.20*sin(pi*blend)*moving;
end

for k = 1:numel(scene.products)
    actor = scene.products{k};
    hasProduct = k <= size(positions,1);
    if hasProduct
        actor.Translation = positions(k,:);
    end
    actor.Hidden = ~hasProduct;
end
end

function position = sharedPosition(scene,status)
position = scene.sharedHome;
working = find(ismember(status(4:5),[4 7 8]),1);
if ~isempty(working)
    position = [scene.stationPositions(working+3,1), -1.50, 0.07];
end
end

function [positions, ids, station, rack, slot] = visibleProducts(scene,snapshot)
active = find(snapshot(22:27) > 0);
positions = scene.stationPositions(active,:);
ids = reshape(snapshot(21+active),[],1);
station = reshape(active,[],1);
rack = zeros(numel(active),1);
slot = zeros(numel(active),1);
for s = 1:6
    count = snapshot(s+1);
    positions = [positions; scene.rackPositions{s}(1:count,:)]; %#ok<AGROW>
    slots = (1:count).';
    slotWidth = max(scene.capacity);
    rackIds = -(slotWidth*s+slots);
    if numel(snapshot) >= 100 && s > 1
        slotWidth = (numel(snapshot)-76)/6;
        rackIds = reshape(snapshot(76+slotWidth*(s-1)+slots),[],1);
    end
    ids = [ids; rackIds]; %#ok<AGROW>
    station = [station; zeros(count,1)]; %#ok<AGROW>
    rack = [rack; repmat(s,count,1)]; %#ok<AGROW>
    slot = [slot; slots]; %#ok<AGROW>
end
end

function target = legacyTargets(target,ids,station,rack,slot, ...
        nextPositions,nextIds,nextStation,nextRack,nextSlot)
% Saved legacy traces omit IDs in racks. Infer FIFO handoffs from the
% adjacent station IDs and counts while keeping the saved occupancies.
for s = 2:6
    currentStation = find(station == s-1,1);
    followingStation = find(nextStation == s,1);
    currentSlots = find(rack == s);
    if ~isempty(followingStation) && ~ismember(nextIds(followingStation),ids) && ~isempty(currentSlots)
        target(currentSlots(1),:) = nextPositions(followingStation,:);
        for k = 2:numel(currentSlots)
            hit = find(nextRack == s & nextSlot == slot(currentSlots(k))-1,1);
            if ~isempty(hit)
                target(currentSlots(k),:) = nextPositions(hit,:);
            end
        end
    end
    if ~isempty(currentStation)
        match = find(nextIds == ids(currentStation),1);
        if isempty(match)
            match = find(nextRack == s,1,"last");
        end
        if ~isempty(match)
            target(currentStation,:) = nextPositions(match,:);
        end
    end
end
end
