program MapExplorerChecks;

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, Winapi.Messages, System.Classes, System.SysUtils, System.Types,
  Vcl.Forms, Vcl.Controls, Vcl.Graphics,
  VCLTee.Chart, VCLTee.TeeMapSeries, VCLTee.TeeWorldSeries, MapExplorerForm;

const
  MemberCounts: array[TCountryGroupMap] of Integer =
    (27,21,30,4,29,3,5,3,4,11,6,7,19);

var
  Chart: TChart;
  Series: TWorldSeries;
  Bitmap: TBitmap;
  I: Integer;

procedure Check(OK: Boolean; const Msg: string);
begin
  if not OK then raise Exception.Create(Explorer.Maps.Text+' '+Msg);
end;

procedure ClickAt(Lon, Lat: Double; const Code: string);
var
  X, Y, K: Integer;
begin
  Chart.Draw(Bitmap.Canvas,Rect(0,0,Bitmap.Width,Bitmap.Height));
  X:=Series.CalcXPosValue(Lon);
  Y:=Series.CalcYPosValue(Lat);
  if Code='35' then
  begin
    Chart.Perform(WM_MOUSEMOVE,0,MakeLParam(X,Y));
    Check(Chart.Hint=Series.Shapes.ByCode[Code].Text,'Canary Islands tooltip');
    // Simulate the paint message after hover on the offscreen chart.
    Chart.Draw(Bitmap.Canvas,Rect(0,0,Bitmap.Width,Bitmap.Height));
  end;
  Chart.OnMouseDown(Chart,mbLeft,[],X,Y);
  Chart.OnMouseUp(Chart,mbLeft,[],X,Y);
  K:=Explorer.Entities.ItemIndex;
  Check(K>=0,'No polygon selected at '+Code);
  Check(Series.Shapes.ByCode[Code]<>nil,'Unknown polygon '+Code);
  K:=Series.Shapes.ByCode[Code].Index;
  Check(Explorer.Entities.Items.Objects[Explorer.Entities.ItemIndex]=Series.Shapes[K],
    'Expected '+Code+', got '+Explorer.Detail.Caption);
  Check(Series.ValueColor[K]=$003F87FB,'Highlight '+Code);
  Writeln(Explorer.Detail.Caption);
end;

procedure CheckHit(Lon, Lat: Double; const Code: string);
var
  K: Integer;
begin
  Chart.Draw(Bitmap.Canvas,Rect(0,0,Bitmap.Width,Bitmap.Height));
  K:=Series.Clicked(Series.CalcXPosValue(Lon),Series.CalcYPosValue(Lat));
  Check((K>=0) and (Series.Shapes[K].Code=Code),'Hit test '+Code);
end;

procedure CheckCatalonia(Lon, Lat: Double);
var
  X, Y, Index: Integer;
  Previous: TWorldMap;
begin
  Previous:=Series.Map;
  Index:=Explorer.Maps.ItemIndex;
  Chart.Draw(Bitmap.Canvas,Rect(0,0,Bitmap.Width,Bitmap.Height));
  X:=Series.CalcXPosValue(Lon);
  Y:=Series.CalcYPosValue(Lat);
  Chart.OnMouseDown(Chart,mbLeft,[],X,Y);
  Chart.OnMouseUp(Chart,mbLeft,[],X,Y);
  Check(Series.Map=wmCataloniaVegueries,'Catalonia click');
  Check(Explorer.Maps.Items.Count=3,'Catalonia levels');
  Explorer.SpainButton.Click;
  Check(Series.Map=Previous,'Return to Spain level');
  Explorer.WorldButton.Click;
  Explorer.Maps.ItemIndex:=Index;
  Explorer.MapsChange(nil);
end;

procedure CheckNavigation;
var
  X, Y, Total: Integer;
begin
  with Explorer do
  begin
    Check((Language.ItemIndex=0) and (MapTab.Caption='Map'),'Default English');
    Check(Series.Map=wmWorld,'Initial map');
    Check(Series.Pen.Visible,'Initial borders');
    Total:=Entities.Count;
    AvailableOnly.Checked:=True;
    Writeln(Entities.Count,' countries with maps out of ',Total);
    Check((Entities.Count>60) and (Entities.Count<Total),'Country filter');
    Search.Text:='Angola';
    Check(Entities.Count=0,'Unavailable country');
    AvailableOnly.Checked:=False;
    Check(Entities.Count=1,'Restore country list');
    Search.Clear;
    Borders.Checked:=False;
    Check(not Series.Pen.Visible,'Hide borders');
    ClickAt(-3.7,40.42,'ES');
    Chart.Draw(Bitmap.Canvas,Rect(0,0,Bitmap.Width,Bitmap.Height));
    X:=Series.CalcXPosValue(-3.7);
    Y:=Series.CalcYPosValue(40.42);
    Chart.TabStop:=False;
    Chart.Hover.Visible:=True;
    Chart.Perform(WM_MOUSEMOVE,0,MakeLParam(X,Y));
    Check(Chart.Hint=Series.Shapes.ByCode['ES'].Text,'Country tooltip: '+Chart.Hint);
    Check(Chart.Cursor=crHandPoint,'Hand cursor');
    Chart.Perform(WM_MOUSEMOVE,0,MakeLParam(1,1));
    Check(Chart.Cursor<>crHandPoint,'Cursor outside polygon');
    Check(Chart.Hint='','Stale tooltip outside polygon');
    // The offscreen chart may not track the mouse, so seed the real polygon index.
    Series.Selected.HoverIndex:=Series.Shapes.ByCode['ES'].Index;
    Check(Series.Selected.HoverIndex>=0,'World hover over Spain');
    Chart.Draw(Bitmap.Canvas,Rect(0,0,Bitmap.Width,Bitmap.Height));
    Chart.Perform(WM_LBUTTONDOWN,MK_LBUTTON,MakeLParam(X,Y));
    Chart.Perform(WM_LBUTTONUP,0,MakeLParam(X,Y));
    Chart.Draw(Bitmap.Canvas,Rect(0,0,Bitmap.Width,Bitmap.Height));
    Chart.Perform(WM_LBUTTONDBLCLK,MK_LBUTTON,MakeLParam(X,Y));
    Chart.Perform(WM_LBUTTONUP,0,MakeLParam(X,Y));
    Check(Series.Selected.HoverIndex=-1,'Stale World hover after Spain double click');
    Chart.Draw(Bitmap.Canvas,Rect(0,0,Bitmap.Width,Bitmap.Height));
    Check(Series.Map=wmSpainRegions,'Spain double click');
    Check(Maps.Items.Count=3,'Spain has three national levels');
    Series.Selected.HoverIndex:=Series.Shapes.Count-1;
    Maps.ItemIndex:=Maps.Items.IndexOfObject(TObject(Ord(wmSpain)));
    MapsChange(nil);
    Check(Series.Selected.HoverIndex=-1,'Stale hover after changing level');
    Check((Series.Map=wmSpain) and (Maps.Items.Count=3),'Switch to provinces');
    MapFilter.Text:='Municipalities';
    Check((Maps.Items.Count=1) and (Series.Map=wmSpainMunicipalities),'Spain only');
    MapFilter.Clear;
    Check(Maps.Items.Count=3,'Clear text within Spain');
    Check(not Series.Pen.Visible,'Keep borders hidden');
    WorldButton.Click;
    Check(Series.Map=wmWorld,'Return to World');
    Search.Text:='IND';
    EntitiesDblClick(nil);
    Check(Series.Map=wmIndiaStates,'India list navigation');
    Check(Maps.Items.Count=3,'India levels');
    MapFilter.Text:='Portugal';
    Check((Maps.Items.Count=0) and WorldButton.Enabled,'Return after empty filter');
    WorldButton.Click;
    Borders.Checked:=True;
    Check(Series.Pen.Visible,'Show borders');
  end;
end;

procedure CheckHierarchy;
  procedure Choose(M: TWorldMap);
  begin
    Explorer.Maps.ItemIndex:=Explorer.Maps.Items.IndexOfObject(TObject(Ord(M)));
    Explorer.MapsChange(Explorer.Maps);
  end;

  procedure OpenAt(Lon, Lat: Double);
  var X,Y: Integer;
  begin
    Chart.Draw(Bitmap.Canvas,Rect(0,0,Bitmap.Width,Bitmap.Height));
    X:=Series.CalcXPosValue(Lon);
    Y:=Series.CalcYPosValue(Lat);
    Chart.Perform(WM_LBUTTONDBLCLK,MK_LBUTTON,MakeLParam(X,Y));
    Chart.Perform(WM_LBUTTONUP,0,MakeLParam(X,Y));
  end;
begin
  with Explorer do
  begin
    Search.Text:='PHL';
    EntitiesDblClick(nil);
    Check((Series.Map=wmPhilippinesRegions) and (Maps.Items.Count=4),'Philippines entry');
    Search.Text:='PHL.013';
    EntitiesDblClick(nil);
    Check((Series.Map=wmPhilippinesProvinces) and (Entities.Count=4),'Metro Manila districts');
    Search.Text:='PHL.013.001';
    EntitiesDblClick(nil);
    Check((Series.Map=wmPhilippinesMunicipalities) and (Entities.Count=1),'City of Manila');
    OpenAt(120.98588,14.59934);
    Check((Series.Map=wmPhilippinesBarangays) and (Entities.Count=899),'Manila barangays');
    ClickAt(120.97972,14.58250,'PHL.013.001.001.652');
    Search.Text:='PHL.001.001.001.001';
    Check(Entities.Count=0,'Filtered barangay outside Manila');
    BackButton.Click;
    Check((Series.Map=wmPhilippinesMunicipalities) and (Entities.Count=1),'Back to Manila');
    BackButton.Click;
    Check(Series.Map=wmPhilippinesProvinces,'Back to districts');
    BackButton.Click;
    Check(Series.Map=wmPhilippinesRegions,'Back to regions');
    WorldButton.Click;
    Search.Text:='FRA';
    EntitiesDblClick(nil);
    Check(Series.Map=wmFranceRegions,'France entry');
    OpenAt(2.35,48.86);
    Check((Series.Map=wmFrance) and (Entities.Count=8),'Ile-de-France departments');
    Search.Text:='75';
    EntitiesDblClick(nil);
    Check((Series.Map=wmFranceMunicipalities) and (Entities.Count=1),'Paris commune');
    ClickAt(2.35,48.86,'75056');
    BackButton.Click;
    BackButton.Click;
    Search.Text:='Guadeloupe';
    EntitiesDblClick(nil);
    Check((Series.Map=wmFranceMunicipalities) and (Entities.Count=32),'Guadeloupe communes');
    WorldButton.Click;
    Search.Text:='GBR';
    EntitiesDblClick(nil);
    Check(Series.Map=wmUKNUTS,'UK entry');
    OpenAt(-0.21,51.4);
    Check((Series.Map=wmUK) and (Entities.Count=32),'London counties');
    WorldButton.Click;
    Choose(wmNetherlandsProvinces);
    Search.Text:='NH';
    EntitiesDblClick(nil);
    Check((Series.Map=wmNetherlandsMunicipalities) and (Entities.Count=48),'North Holland');
    ClickAt(4.90,52.37,'363');
    WorldButton.Click;
    Choose(wmChileRegions);
    Search.Text:='CHL.013';
    EntitiesDblClick(nil);
    Check((Series.Map=wmChileProvinces) and (Entities.Count=6),'Santiago provinces');
    OpenAt(-70.65,-33.45);
    Check((Series.Map=wmChileCommunes) and (Entities.Count=32),'Santiago communes');
    ClickAt(-70.65,-33.45,'CHL.013.001.001');
    WorldButton.Click;
    Choose(wmBelgiumProvinces);
    Search.Text:='BE-BRU';
    EntitiesDblClick(nil);
    Check((Series.Map=wmBelgiumMunicipalities) and (Entities.Count=19),'Brussels municipalities');
    BackButton.Click;
    Choose(wmColombiaDepartments);
    Search.Text:='05';
    EntitiesDblClick(nil);
    Check((Series.Map=wmColombiaMunicipalities) and (Entities.Count=125),'Antioquia municipalities');
    BackButton.Click;
    Choose(wmCataloniaVegueries);
    OpenAt(2.824,41.984);
    Check((Series.Map=wmCataloniaComarques) and (Entities.Count=7),'Girona counties');
    OpenAt(2.824,41.984);
    Check((Series.Map=wmCatalonia) and (Entities.Count=27),'Girones municipalities');
    ClickAt(2.824,41.984,'170792');
    Check(Series.MinXValue>2,'Filtered bounds');
    Search.Text:='170307';
    Check(Entities.Count=0,'Hidden Cabanes');
    BackButton.Click;
    Check((Entities.Count=7) and (Entities.ItemIndex>=0),'Return to Girona');
    BackButton.Click;
    Check((Entities.Count=9) and not BackButton.Visible,'Return to Catalonia');
    Search.Text:='07';
    EntitiesDblClick(nil);
    Search.Text:='06';
    EntitiesDblClick(nil);
    Check(Entities.Count=8,'Anoia in Catalunya Central');
    BackButton.Click;
    BackButton.Click;
    Search.Text:='08';
    EntitiesDblClick(nil);
    Search.Text:='06';
    EntitiesDblClick(nil);
    Check(Entities.Count=25,'Anoia in Penedes');
    WorldButton.Click;
    Choose(wmEU27);
    Search.Text:='PT';
    EntitiesDblClick(nil);
    Check(Series.Map=wmPortugalDistricts,'EU to Portugal');
    BackButton.Click;
    Check(Series.Map=wmEU27,'Back to EU');
    Choose(wmUSAHawaiiAlaska);
    Search.Text:='CA';
    EntitiesDblClick(nil);
    Check((Series.Map=wmUSAAlaskaCounties) and (Entities.Count=58),'California counties');
    BackButton.Click;
    Check(Search.Text='CA','Restore query');
    Choose(wmIndiaStates);
    Search.Text:='AP';
    EntitiesDblClick(nil);
    Check((Series.Map=wmIndiaDistricts) and (Entities.Count>0) and (Entities.Count<693),'India districts');
    WorldButton.Click;
    Check(not BackButton.Visible,'Clear navigation');
  end;
end;

procedure CheckGeo;
var I: Integer;
begin
  with Explorer do
  begin
    Pages.ActivePage:=GeoTab;
    PagesChange(nil);
    Check(GeoGrid.Visible and (GeoGrid.RowCount>200),GeoInfo.Caption);
    GeoTables.ItemIndex:=GeoTables.Items.IndexOf('Algeria / Provinces');
    Check(GeoTables.ItemIndex>0,'Missing Geo-only level');
    GeoTableChange(GeoTables);
    Check(GeoGrid.RowCount=70,'Current Algeria provinces');
    GeoGrid.PaintTo(Bitmap.Canvas.Handle,0,0);
    GeoSearch.Text:='Adrar';
    Check(GeoGrid.RowCount=2,'Geo alias filter');
    Maps.ItemIndex:=Maps.Items.IndexOfObject(TObject(Ord(wmCatalonia)));
    MapsChange(Maps);
    Check(GeoGrid.RowCount=948,'Municipalities grid');
    GeoGrid.Row:=3;
    Check(Entities.ItemIndex>=0,'Grid to list');
    I:=Entities.ItemIndex;
    Entities.ItemIndex:=-1;
    EntitiesClick(nil);
    Entities.ItemIndex:=I;
    EntitiesClick(nil);
    Check(GeoGrid.Row=3,'List to grid');
    Check(Entities.ItemIndex=2,'Same list and grid order');
    Search.Text:='170792';
    Check(GeoGrid.Visible and (GeoGrid.RowCount=2),'Girona selection');
    Language.ItemIndex:=1;
    LanguageChange(Language);
    Check((MapTab.Caption='Mapa') and (GeoTables.Text='Selecció del mapa'),'Catalan');
    Language.ItemIndex:=0;
    LanguageChange(Language);
    Check((GeoTables.Text='Map selection') and (Search.Text='170792') and
      (Entities.Count=1) and (Series.Map=wmCatalonia),'Restore English');
    GeoSearch.Text:='Cabanes';
    Check(not GeoGrid.Visible,'Empty grid');
    GeoSearch.Clear;
    Check(GeoGrid.Visible,'Clear grid filter');
    GeoSearch.Text:='Girona';
    Check(GeoGrid.Visible and (GeoGrid.RowCount=2),'Municipality name in Geo');
    GeoSearch.Clear;
    for I:=1 to GeoTables.Items.Count-1 do
    begin
      GeoTables.ItemIndex:=I;
      GeoTableChange(GeoTables);
      Check(GeoGrid.Visible,GeoTables.Text);
      GeoGrid.PaintTo(Bitmap.Canvas.Handle,0,0);
    end;
    Writeln(GeoTables.Items.Count-1,' Geo tables checked');
    Pages.ActivePage:=MapTab;
    WorldButton.Click;
  end;
end;

procedure CheckMaps;
var
  I, J: Integer;
  Codes: TArray<string>;
  M: TWorldMap;
begin
  with Explorer do
  begin
    Check(Maps.Items.Count=Ord(High(TWorldMap))+1,'Gallery count');
    for I:=0 to Maps.Items.Count-1 do
    begin
      Maps.ItemIndex:=I;
      MapsChange(nil);
      Chart.Draw(Bitmap.Canvas,Rect(0,0,Bitmap.Width,Bitmap.Height));
      Check(Entities.Count>0,'Missing entities');
      Pages.ActivePage:=GeoTab;
      PagesChange(nil);
      Check(GeoGrid.Visible and (GeoGrid.RowCount=Entities.Count+1),GeoInfo.Caption);
      Check(Pos('without a Geo match',GeoInfo.Caption)=0,GeoInfo.Caption);
      if Series.Map=wmWorld then
      begin
        GeoSearch.Text:='MAP-SIACHEN';
        Check(GeoGrid.Visible and (GeoGrid.RowCount=2),'World map feature');
        GeoSearch.Clear;
      end;
      GeoGrid.PaintTo(Bitmap.Canvas.Handle,0,0);
      Pages.ActivePage:=MapTab;
      if Series.Map in [Low(TCountryGroupMap)..High(TCountryGroupMap)] then
      begin
        Check(Entities.Count=MemberCounts[Series.Map],'Membership count');
        SetLength(Codes,Entities.Count);
        for J:=0 to Entities.Count-1 do
          Codes[J]:=CountryAlpha3(TTeePolygon(Entities.Items.Objects[J]).Code);
        Check(TryCountryGroup(Codes,M) and (M=Series.Map),'ISO membership');
      end;
      case Series.Map of
        wmCatalonia:
          begin
            ClickAt(2.824,41.984,'170792');
            ClickAt(2.977,42.309,'170307');
            ClickAt(2.17,41.39,'080193');
          end;
        wmCataloniaComarques:
          begin
            ClickAt(2.824,41.984,'20');
            Search.Text:='Girones';
            Check((Entities.Count=1) and (Pos('20',Detail.Caption)>0),'Accent search');
            ZoomButtonClick(nil);
            ResetButtonClick(nil);
          end;
        wmCataloniaVegueries: ClickAt(2.824,41.984,'02');
        wmThailandDistricts: ClickAt(98.951,18.786,'THA.039.001');
        wmAustriaMunicipalities: ClickAt(16.37,48.21,'90001');
        wmNewZealandTerritorialAreas: ClickAt(172.63,-43.53,'NZL.011.004');
        wmPortugalDistricts:
          begin
            ClickAt(-12.4,37.65,'30');
            ClickAt(-10.9,39.79,'20');
          end;
        wmPortugalRegions:
          begin
            ClickAt(-12.4,37.65,'I');
            ClickAt(-10.9,39.79,'I');
          end;
        wmPortugalParishes:
          begin
            // At national scale some Lisbon parishes are less than one pixel wide.
            Chart.ZoomRect(Rect(Series.CalcXPosValue(-9.6),Series.CalcYPosValue(39.1),
                                Series.CalcXPosValue(-8.7),Series.CalcYPosValue(38.4)));
            ClickAt(-9.139,38.754,'110654');
            ResetButtonClick(nil);
          end;
        wmPeruDistricts: ClickAt(-71.981,-13.486,'PER.008.001.001');
        wmPhilippinesMunicipalities:
          begin
            Check(Entities.Count=1641,'Philippine municipalities');
            ClickAt(120.91417,18.44225,'PHL.001.001.001');
          end;
        wmPhilippinesBarangays:
          begin
            Check(Entities.Count=42047,'Barangay count');
            ClickAt(120.91417,18.44225,'PHL.001.001.001.001');
          end;
        wmPhilippinesProvinces: ClickAt(119.47,10.537,'PHL.016.004');
        wmBangladeshUpazilas: ClickAt(89.033,24.718,'BD50640085');
        wmEgyptDistricts: ClickAt(31.225,30.049,'EGY.001.018');
        wmSpainMunicipalities:
          begin
            CheckHit(2.946,35.988,'35016');
            Chart.ZoomRect(Rect(Series.CalcXPosValue(2.2),Series.CalcYPosValue(42.7),
                                Series.CalcXPosValue(3.4),Series.CalcYPosValue(41.5)));
            CheckHit(2.977,42.309,'17030');
            CheckHit(2.824,41.984,'17079');
            CheckCatalonia(2.824,41.984);
            ResetButtonClick(nil);
          end;
        wmItalyMunicipalities: ClickAt(12.49,41.89,'058091');
        wmItalyProvinces: ClickAt(12.49,41.89,'58');
        wmArgentinaDepartments: ClickAt(-60.68,-32.95,'82084');
        wmBeninDepartments: ClickAt(2.61,6.50,'BJ-OU');
        wmCameroonRegions: ClickAt(11.52,3.87,'CM-CE');
        wmEthiopiaRegions:
          begin
            ClickAt(38.75,9.02,'ETH001');
            ClickAt(42.12,9.31,'ETH007');
          end;
        wmGabonProvinces: ClickAt(9.46,0.41,'GA-1');
        wmLesothoDistricts: ClickAt(27.49,-29.32,'LS-A');
        wmNamibiaRegions: ClickAt(17.08,-22.56,'NA-KH');
        wmRwandaProvinces: ClickAt(30.06,-1.95,'RW-01');
        wmTanzaniaRegions: ClickAt(35.75,-6.17,'TZ-03');
        wmTogoRegions: ClickAt(1.22,6.15,'TG-M');
        wmTunisiaGovernorates: ClickAt(10.18,36.80,'TN-11');
        wmUgandaRegions: ClickAt(32.58,0.32,'UG-C');
        wmZambiaProvinces: ClickAt(28.28,-15.42,'ZM-09');
        wmZimbabweProvinces: ClickAt(31.05,-17.83,'ZW-HA');
        wmEswatiniRegions: ClickAt(31.13,-26.32,'SZ-HH');
        wmAlgeriaProvinces48: ClickAt(3.05,36.75,'16');
        wmMoroccoRegions: ClickAt(-6.84,34.02,'MA-04');
        wmFranceRegions:
          begin
            Check(Entities.Count=27,'French regions');
            ClickAt(2.35,48.86,'11');
            ClickAt(-4.03,43.93,'3');
          end;
        wmFranceMunicipalities:
          begin
            Check(Entities.Count=34935,'French municipalities');
            Check(Series.MinXValue>-7,'Overseas inset');
            ClickAt(2.35,48.86,'75056');
          end;
        wmUKNUTS: ClickAt(-0.21,51.4,'UKI');
        wmNetherlandsMunicipalities: ClickAt(4.90,52.37,'363');
        wmChileProvinces: ClickAt(-70.65,-33.45,'CHL.013.001');
        wmChileCommunes: Check(Entities.Count=345,'Chile communes');
        wmBelgiumMunicipalities: ClickAt(4.352,50.847,'21004');
        wmColombiaMunicipalities:
          begin
            ClickAt(-75.57,6.25,'05001');
            ClickAt(-74.08,4.61,'11001');
          end;
        wmGhanaRegions: ClickAt(-0.2,5.56,'GH-AA');
        wmKenyaCounties: ClickAt(36.82,-1.286,'KE-30');
        wmSenegalRegions: ClickAt(-17.45,14.7,'SN-DK');
        wmPolandMunicipalities: ClickAt(21.01,52.23,'1465011');
        wmSpainRegions:
          begin
            ClickAt(2.8,35.9,'4');
            CheckCatalonia(2.17,41.39);
          end;
        wmSpain:
          begin
            ClickAt(3.157,36.004,'35');
            CheckCatalonia(2.0,41.65);
          end;
        wmGermanyStates: ClickAt(11.58,48.14,'BY');
        wmFinlandRegions: ClickAt(24.94,60.22,'FI-18');
        wmIrelandCounties: ClickAt(-6.3,53.35,'IE-D');
        wmIndiaStates: ClickAt(77.59,12.97,'KA');
        wmSouthKoreaProvinces: ClickAt(126.98,37.56,'11');
        wmRussiaSubjects: ClickAt(37.62,55.75,'77');
        wmEU27:
          begin
            ClickAt(-3.7,40.42,'ES');
            Search.Text:='ESP';
            Check(Pos('724',Detail.Caption)>0,'ISO alpha-3');
            Search.Text:='724';
            Check(Pos('ESP',Detail.Caption)>0,'ISO numeric');
          end;
      end;
    end;
    MapFilter.Text:='zzzzzz';
    Check(Maps.Items.Count=0,'Empty filter');
    MapFilter.Text:='Catalonia';
    Check(Maps.Items.Count=3,'Catalonia levels');
    MapFilter.Clear;
    Writeln(Maps.Items.Count,' maps checked');
  end;
end;

begin
  Application.Initialize;
  Application.CreateForm(TExplorer,Explorer);
  Bitmap:=TBitmap.Create;
  try
    Bitmap.SetSize(1200,900);
    for I:=0 to Explorer.ComponentCount-1 do
      if Explorer.Components[I] is TChart then Chart:=TChart(Explorer.Components[I]);
    Series:=TWorldSeries(Chart[0]);
    CheckNavigation;
    CheckHierarchy;
    CheckGeo;
    CheckMaps;
  finally
    Bitmap.Free;
    Explorer.Free;
  end;
end.
