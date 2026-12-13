function path = exportAssemblyFlowchart()
%EXPORTASSEMBLYFLOWCHART Illustrate the handoff after unloading at S1-S5.
folder = fullfile(assemblyProjectRoot(),'outputs','simevents_migration','figures');
if ~isfolder(folder), mkdir(folder); end
path = fullfile(folder,'Gambar_02_02_Alur_Pemindahan.png');
fig = figure('Color','white','Visible','off','Position',[50 50 920 470]);
cleanup = onCleanup(@() close(fig));
ax = axes(fig,'Position',[0 0 1 1],'Visible','off','XLim',[0 920],'YLim',[0 470]);
hold(ax,'on');
ink = [0.09 0.16 0.21];
blue = [0.89 0.94 0.97];
label(460,440,'Pemindahan Gizmo dari S1–S5','bold',19);
boxAt(260,360,370,68,1,'Pembongkaran selesai',blue);
arrow([260 260],[326 274]);
patch(ax,[65 260 455 260],[203 274 203 132],'white','EdgeColor',ink,'LineWidth',1.3);
label(260,203,'Ada slot kosong?','normal',17);
arrow([455 610],[203 203]);
label(530,226,'Tidak','italic',15);
boxAt(746,203,272,78,0,{'Tahan Gizmo','di stasiun asal'},[1 1 1]);
arrow([746 746 260],[242 301 301]);
label(566,324,'Saat slot tersedia','italic',15);
arrow([260 260],[132 85]);
label(295,108,'Ya','italic',15);
boxAt(260,51,426,68,0,'Masukkan ke ujung antrean FIFO',blue);
arrow([473 597],[51 51]);
boxAt(740,51,286,68,1,'Stasiun asal bebas',blue);
drawnow;
exportgraphics(fig,path,'Resolution',150);

    function label(x,y,s,style,pt)
        text(ax,x,y,s,'HorizontalAlignment','center','VerticalAlignment','middle', ...
            'FontName','Times New Roman','FontSize',pt,'Color',ink, ...
            'FontWeight',stringWeight(style),'FontAngle',stringAngle(style));
    end
    function boxAt(x,y,w,h,curve,s,fill)
        rectangle(ax,'Position',[x-w/2 y-h/2 w h],'Curvature',[curve*h/w curve], ...
            'FaceColor',fill,'EdgeColor',ink,'LineWidth',1.3);
        label(x,y,s,'normal',17);
    end
    function arrow(x,y)
        plot(ax,x,y,'Color',ink,'LineWidth',1.3);
        d = [x(end)-x(end-1) y(end)-y(end-1)];
        d = d/norm(d);
        tip = [x(end) y(end)];
        p = tip + [0 0; -13 6; -13 -6]*[d; -d(2) d(1)];
        patch(ax,p(:,1),p(:,2),ink,'EdgeColor','none');
    end
end

function w = stringWeight(style)
w = 'normal';
if strcmp(style,'bold'), w = 'bold'; end
end

function a = stringAngle(style)
a = 'normal';
if strcmp(style,'italic'), a = 'italic'; end
end
