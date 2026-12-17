program MapExplorerChecks;

{$APPTYPE CONSOLE}

uses
  System.Classes, System.SysUtils, System.Types,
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

procedure CheckNavigation;
var
  X, Y, Total: Integer;
begin
  with Explorer do
  begin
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
    Chart.OnMouseDown(Chart,mbLeft,[ssDouble],X,Y);
    Chart.OnMouseUp(Chart,mbLeft,[],X,Y);
    Check(Series.Map=wmSpainRegions,'Spain double click');
    Check(Maps.Items.Count=3,'Spain has three national levels');
    Maps.ItemIndex:=Maps.Items.IndexOfObject(TObject(Ord(wmSpain)));
    MapsChange(nil);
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
        wmPortugalParishes:
          begin
            // At national scale some Lisbon parishes are less than one pixel wide.
            Chart.ZoomRect(Rect(Series.CalcXPosValue(-9.6),Series.CalcYPosValue(39.1),
                                Series.CalcXPosValue(-8.7),Series.CalcYPosValue(38.4)));
            ClickAt(-9.139,38.754,'110654');
            ResetButtonClick(nil);
          end;
        wmPeruDistricts: ClickAt(-71.981,-13.486,'PER.008.001.001');
        wmPhilippinesProvinces: ClickAt(119.47,10.537,'PHL.016.004');
        wmBangladeshUpazilas: ClickAt(89.033,24.718,'BD50640085');
        wmEgyptDistricts: ClickAt(31.225,30.049,'EGY.001.018');
        wmSpainMunicipalities:
          begin
            Chart.ZoomRect(Rect(Series.CalcXPosValue(2.2),Series.CalcYPosValue(42.7),
                                Series.CalcXPosValue(3.4),Series.CalcYPosValue(41.5)));
            ClickAt(2.824,41.984,'17079');
            ClickAt(2.977,42.309,'17030');
            ResetButtonClick(nil);
          end;
        wmItalyMunicipalities: ClickAt(12.49,41.89,'058091');
        wmItalyProvinces: ClickAt(12.49,41.89,'58');
        wmArgentinaDepartments: ClickAt(-60.68,-32.95,'82084');
        wmPolandMunicipalities: ClickAt(21.01,52.23,'1465011');
        wmSpainRegions: ClickAt(2.17,41.39,'8');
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
    CheckMaps;
  finally
    Bitmap.Free;
    Explorer.Free;
  end;
end.
