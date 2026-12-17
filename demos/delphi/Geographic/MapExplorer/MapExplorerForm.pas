unit MapExplorerForm;

interface

uses
  System.Classes, System.SysUtils, System.Types,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics,
  VCLTee.Chart, VCLTee.TeeMapSeries, VCLTee.TeeWorldSeries;

type
  TLevel = record
    Map: TWorldMap;
    Country, Filter, Query, Selection, Keys, ParentKey, Path: string;
  end;

  TExplorer = class(TForm)
    Sidebar, View, Detail: TPanel;
    Heading, MapLabel, SearchLabel, CountLabel: TLabel;
    Maps: TComboBox;
    MapFilter: TEdit;
    ZoomButton, CopyButton, ExportButton: TButton;
    Search: TEdit;
    Entities: TListBox;
    ClearButton, ResetButton: TButton;
    Toolbar: TPanel;
    BackButton, WorldButton, SpainButton: TButton;
    Borders, AvailableOnly: TCheckBox;
    procedure BackButtonClick(Sender: TObject);
    procedure SpainButtonClick(Sender: TObject);
    procedure WorldButtonClick(Sender: TObject);
    procedure BordersClick(Sender: TObject);
    procedure EntitiesDblClick(Sender: TObject);
    procedure MapFilterChange(Sender: TObject);
    procedure ZoomButtonClick(Sender: TObject);
    procedure CopyButtonClick(Sender: TObject);
    procedure ExportButtonClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure MapsChange(Sender: TObject);
    procedure SearchChange(Sender: TObject);
    procedure EntitiesClick(Sender: TObject);
    procedure ClearButtonClick(Sender: TObject);
    procedure ResetButtonClick(Sender: TObject);
  private
    History: TArray<TLevel>;
    Keys, ParentKey, Path, CountryFilter: string;
    SpainLevel: TWorldMap;
    CanaryBounds: TRectF;
    Titles: array[TWorldMap] of string;
    Chart: TChart;
    Series: TWorldSeries;
    Selected: TTeePolygon;
    Pressed: TPoint;
    Updating, DoublePressed, Filtered: Boolean;
    procedure ClearLevels;
    function DrillDown: Boolean;
    procedure PositionCanaries;
    procedure DrawCanaryFrame(Sender: TObject);
    function IsCatalonia(P: TTeePolygon): Boolean;
    function Destination(P: TTeePolygon): TWorldMap;
    function LandColor(P: TTeePolygon): TColor;
    procedure RebuildMaps(Preferred: TWorldMap);
    procedure Navigate(M: TWorldMap);
    function Description(P: TTeePolygon): string;
    procedure Highlight(P: TTeePolygon);
    procedure PointerDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure PointerUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
  end;

var
  Explorer: TExplorer;

implementation

uses Winapi.Windows, System.Math, Vcl.Clipbrd, Vcl.Dialogs;

{$R *.dfm}

const
  Land = $00BB9871;
  Unavailable = $00E8E4E0;
  Accent = $003F87FB;

function Matches(const Text, Query: string): Boolean;
begin
  Result:=(Query='') or (Winapi.Windows.FindNLSStringEx(nil,
    FIND_FROMSTART or NORM_IGNORECASE or NORM_IGNORENONSPACE,
    PChar(Text),Length(Text),PChar(Query),Length(Query),nil,nil,nil,0)>=0);
end;

procedure TExplorer.FormCreate(Sender: TObject);
var
  I: Integer;
  M: TWorldMap;
  Title: string;
begin
  Chart:=TChart.Create(Self);
  Chart.Parent:=View;
  Chart.Align:=alClient;
  Chart.View3D:=False;
  Chart.Color:=clWhite;
  Chart.Gradient.Visible:=False;
  Chart.BevelOuter:=bvNone;
  Chart.Legend.Visible:=False;
  Chart.Title.Font.Name:='Segoe UI Semibold';
  Chart.Title.Font.Size:=15;
  Chart.Title.Font.Color:=$00452D20;
  Chart.AxisVisible:=False;
  Chart.Walls.Visible:=False;
  Chart.OnAfterDraw:=DrawCanaryFrame;
  Chart.OnMouseDown:=PointerDown;
  Chart.OnMouseUp:=PointerUp;

  Series:=TWorldSeries.Create(Chart);
  Series.ParentChart:=Chart;
  Series.Pen.Visible:=Borders.Checked;
  Series.UsePalette:=False;
  Series.UseColorRange:=False;
  Series.Marks.Visible:=False;

  for M:=Low(TWorldMap) to High(TWorldMap) do
  begin
    Title:='Mapa '+IntToStr(Ord(M));
    for I:=0 to TeeSeriesTypes.Count-1 do
      with TeeSeriesTypes[I] do
        if (SeriesClass=TWorldSeries) and (SubIndex=Ord(M)) then
        begin
          Title:=Description^;
          Break;
        end;
    if M=wmCatalonia then Title:='Catalonia Municipis';
    if M=wmSpain then Title:='Spain Provinces';
    Titles[M]:=Title;
  end;
  RebuildMaps(wmWorld);
end;

function TExplorer.Destination(P: TTeePolygon): TWorldMap;
var
  Code: string;
  M: TWorldMap;
begin
  Result:=wmWorld;
  if not TWorldSeries.IsWorldMap(Series.Map) or (P=nil) then Exit;
  Code:=LowerCase(P.Code);
  if Code='' then Exit;
  if Code='_ko' then Code:='xk';

  // Prefer country-wide administrative divisions over local detail.
  if Code='us' then Exit(wmUSAHawaiiAlaska);
  if Code='gb' then Exit(wmUK);
  if Code='fr' then Exit(wmFrance);
  if Code='jp' then Exit(wmJapan);
  if Code='cn' then Exit(wmChinaProvinces);
  if Code='au' then Exit(wmAustraliaStates);
  if Code='es' then Exit(wmSpainRegions);
  if Code='de' then Exit(wmGermanyStates);

  for M:=Low(TWorldMap) to High(TWorldMap) do
    if (M in RegionalMapSet) and (RegionalInfo(M).ISO=Code) then Exit(M);
end;

function TExplorer.LandColor(P: TTeePolygon): TColor;
begin
  if (Series.Map=wmWorld) and (Destination(P)=wmWorld) then
    Result:=Unavailable
  else
    Result:=Land;
end;

function MapCountry(M: TWorldMap): string;
begin
  case M of
    wmSpain: Result:='es';
    wmGermany: Result:='de';
    wmFrance: Result:='fr';
    wmJapan: Result:='jp';
    wmUK: Result:='gb';
    wmUSA, wmUSAHawaiiAlaska, wmUSACounties, wmUSAAlaskaCounties: Result:='us';
    wmChina, wmChinaProvinces: Result:='cn';
    wmAustraliaStates, wmAustraliaCounties: Result:='au';
    wmCatalonia: Result:='cat';
  else
    if M in RegionalMapSet then Result:=RegionalInfo(M).ISO
    else Result:='';
  end;
end;

function PolygonKey(P: TTeePolygon): string;
begin
  if P.ParentShape<>nil then P:=P.ParentShape;
  Result:=P.Code;
  if Result='' then Result:='#'+IntToStr(P.Index);
end;

function Children(M: TWorldMap; const Key: string; out Target: TWorldMap): string;
begin
  Result:='';
  Target:=wmWorld;
  case M of
    {$I MapHierarchy.inc}
  end;
end;

procedure TExplorer.ClearLevels;
begin
  History:=nil;
  Keys:='';
  ParentKey:='';
  Path:='';
  BackButton.Visible:=False;
end;

function TExplorer.DrillDown: Boolean;
var
  Target: TWorldMap;
  Key, ChildKeys: string;
  L: TLevel;
begin
  Result:=False;
  if Selected=nil then Exit;
  Key:=PolygonKey(Selected);
  // Anoia spans two vegueries. Use the municipal split when entered from above.
  if (Series.Map=wmCataloniaComarques) and (Key='06') and (ParentKey<>'') then
    Key:=Key+'/'+ParentKey;
  Target:=Destination(Selected);
  if Target=wmWorld then
  begin
    ChildKeys:=Children(Series.Map,Key,Target);
    if ChildKeys='' then Exit;
  end
  else ChildKeys:='';

  L.Map:=Series.Map;
  L.Country:=CountryFilter;
  L.Filter:=MapFilter.Text;
  L.Query:=Search.Text;
  L.Selection:=PolygonKey(Selected);
  L.Keys:=Keys;
  L.ParentKey:=ParentKey;
  L.Path:=Path;
  SetLength(History,Length(History)+1);
  History[High(History)]:=L;
  ParentKey:=L.Selection;
  if ChildKeys<>'' then
  begin
    Keys:=' '+ChildKeys+' ';
    if Path<>'' then Path:=Path+' / ';
    Path:=Path+Selected.Text;
  end;
  CountryFilter:=MapCountry(Target);
  Updating:=True;
  try
    MapFilter.Clear;
  finally
    Updating:=False;
  end;
  RebuildMaps(Target);
  Result:=True;
end;

procedure TExplorer.BackButtonClick(Sender: TObject);
var
  L: TLevel;
  I: Integer;
begin
  if Length(History)=0 then Exit;
  L:=History[High(History)];
  SetLength(History,High(History));
  CountryFilter:=L.Country;
  Keys:=L.Keys;
  ParentKey:=L.ParentKey;
  Path:=L.Path;
  Updating:=True;
  try
    MapFilter.Text:=L.Filter;
  finally
    Updating:=False;
  end;
  RebuildMaps(L.Map);
  Search.Text:=L.Query;
  for I:=0 to Entities.Count-1 do
    if PolygonKey(TTeePolygon(Entities.Items.Objects[I]))=L.Selection then
    begin
      Entities.ItemIndex:=I;
      EntitiesClick(nil);
      Break;
    end;
end;

procedure TExplorer.Navigate(M: TWorldMap);
begin
  ClearLevels;
  CountryFilter:=MapCountry(M);
  Updating:=True;
  try
    MapFilter.Clear;
  finally
    Updating:=False;
  end;
  RebuildMaps(M);
end;

procedure TExplorer.SpainButtonClick(Sender: TObject);
begin
  Navigate(SpainLevel);
end;

procedure TExplorer.WorldButtonClick(Sender: TObject);
begin
  Navigate(wmWorld);
end;

procedure TExplorer.BordersClick(Sender: TObject);
begin
  if Assigned(Series) then Series.Pen.Visible:=Borders.Checked;
end;

procedure TExplorer.EntitiesDblClick(Sender: TObject);
begin
  if not DrillDown then ZoomButtonClick(nil);
end;

procedure TExplorer.MapFilterChange(Sender: TObject);
begin
  if Updating then Exit;
  ClearLevels;
  RebuildMaps(Series.Map);
end;

procedure TExplorer.RebuildMaps(Preferred: TWorldMap);
var
  M: TWorldMap;
  Query, Code: string;
begin
  Query:=Trim(MapFilter.Text);
  Maps.Items.BeginUpdate;
  try
    Maps.Clear;
    for M:=Low(TWorldMap) to High(TWorldMap) do
    begin
      Code:=MapCountry(M);
      if (CountryFilter<>'') and (Code<>CountryFilter) then Continue;
      if Matches(Titles[M],Query) or SameText(Code,Query) then
        Maps.Items.AddObject(Titles[M],TObject(NativeInt(Ord(M))));
    end;
    Maps.ItemIndex:=Maps.Items.IndexOfObject(TObject(NativeInt(Ord(Preferred))));
    if (Maps.ItemIndex<0) and (Maps.Items.Count>0) then Maps.ItemIndex:=0;
  finally
    Maps.Items.EndUpdate;
  end;
  Maps.Enabled:=Maps.ItemIndex>=0;
  Chart.Visible:=Maps.Enabled;
  Detail.Visible:=Maps.Enabled;
  WorldButton.Enabled:=not Maps.Enabled or (Series.Map<>wmWorld);
  AvailableOnly.Visible:=Maps.Enabled and (Series.Map=wmWorld);
  Entities.Enabled:=Maps.Enabled;
  Search.Enabled:=Maps.Enabled;
  ResetButton.Enabled:=Maps.Enabled;
  ClearButton.Enabled:=Maps.Enabled;
  if Maps.Enabled then MapsChange(nil)
  else
  begin
    Entities.Clear;
    Highlight(nil);
    CountLabel.Caption:='Cap mapa trobat';
    ExportButton.Enabled:=False;
  end;
end;

function TExplorer.Description(P: TTeePolygon): string;
var
  ISO: string;
begin
  Result:=P.Text;
  if Result='' then
    Result:='Polígon '+IntToStr(P.Index);
  if P.Code<>'' then
    Result:=Result+'  ·  '+P.Code;
  if TWorldSeries.IsWorldMap(Series.Map) then
  begin
    ISO:=CountryAlpha3(P.Code);
    if ISO<>'' then Result:=Result+' / '+ISO+' / '+CountryNumeric(P.Code);
  end;
end;

function TExplorer.IsCatalonia(P: TTeePolygon): Boolean;
var
  Province: string;
begin
  case Series.Map of
    wmSpainRegions: Result:=P.Code='8';
    wmSpain, wmSpainMunicipalities:
      begin
        Province:=Copy(P.Code,1,2);
        Result:=(Province='08') or (Province='17') or
                (Province='25') or (Province='43');
      end;
  else
    Result:=False;
  end;
end;

procedure TExplorer.PositionCanaries;
var
  I: Integer;
  P: TTeePolygon;
  Code: string;
  DX, DY: Single;
begin
  // The legacy province layer uses a different projection and has its own offset.
  if Series.Map=wmSpain then
  begin
    DX:=21;
    DY:=7.5;
  end
  else
  begin
    DX:=18.4;
    DY:=7.9;
  end;
  CanaryBounds:=RectF(180,90,-180,-90);
  for I:=0 to Series.Shapes.Count-1 do
  begin
    P:=Series.Shapes[I];
    if Series.Map=wmSpainRegions then
    begin
      if P.Code<>'4' then Continue;
    end
    else
    begin
      Code:=Copy(P.Code,1,2);
      if (Code<>'35') and (Code<>'38') then Continue;
    end;
    P.Offset.X:=DX;
    P.Offset.Y:=DY;
    CanaryBounds.Left:=Min(CanaryBounds.Left,P.Points.MinXValue+DX);
    CanaryBounds.Right:=Max(CanaryBounds.Right,P.Points.MaxXValue+DX);
    CanaryBounds.Top:=Min(CanaryBounds.Top,P.Points.MinYValue+DY);
    CanaryBounds.Bottom:=Max(CanaryBounds.Bottom,P.Points.MaxYValue+DY);
  end;
end;

procedure TExplorer.DrawCanaryFrame(Sender: TObject);
var
  R: TRect;
  Pad, H: Integer;
begin
  if (Series=nil) or not (Series.Map in [wmSpain,wmSpainRegions,wmSpainMunicipalities])
    or CanaryBounds.IsEmpty then Exit;
  R:=Rect(Series.CalcXPosValue(CanaryBounds.Left),Series.CalcYPosValue(CanaryBounds.Bottom),
          Series.CalcXPosValue(CanaryBounds.Right),Series.CalcYPosValue(CanaryBounds.Top));
  Pad:=ScaleValue(6);
  R.Inflate(Pad,Pad);
  with Chart.Canvas do
  begin
    Font.Name:='Segoe UI';
    Font.Size:=9;
    Font.Color:=$00634931;
    H:=TextHeight('Canàries');
    Dec(R.Top,H+Pad);
    ClipRectangle(Chart.ChartBounds);
    try
      Brush.Style:=bsClear;
      Pen.Style:=psSolid;
      Pen.Width:=1;
      Pen.Color:=$00B8A99A;
      Rectangle(R);
      TextOut(R.Left+Pad,R.Top+Pad div 2,'Canàries');
    finally
      UnClipRectangle;
    end;
  end;
end;

procedure TExplorer.MapsChange(Sender: TObject);
var
  I: Integer;
begin
  if Maps.ItemIndex<0 then Exit;
  if Sender=Maps then ClearLevels;
  Updating:=True;
  Chart.AutoRepaint:=False;
  try
    Selected:=nil;
    Entities.Clear;
    Search.Clear;
    Chart.UndoZoom;
    if Filtered and (Series.Map=TWorldMap(NativeInt(Maps.Items.Objects[Maps.ItemIndex]))) then
      Series.ReloadMap
    else
      Series.Map:=TWorldMap(NativeInt(Maps.Items.Objects[Maps.ItemIndex]));
    if Series.Map in [wmSpain,wmSpainRegions,wmSpainMunicipalities] then
    begin
      SpainLevel:=Series.Map;
      CanaryBounds:=TRectF.Empty;
      if Keys='' then PositionCanaries;
    end;
    Filtered:=Keys<>'';
    BackButton.Visible:=Length(History)>0;
    SpainButton.Visible:=not BackButton.Visible and (CountryFilter='cat') and (SpainLevel<>wmWorld);
    if Path='' then Chart.Title.Text.Text:=Maps.Text
    else Chart.Title.Text.Text:=Path+' / '+Maps.Text;
    WorldButton.Enabled:=Series.Map<>wmWorld;
    AvailableOnly.Visible:=Series.Map=wmWorld;
    Series.Pen.Visible:=Borders.Checked;
    for I:=0 to Series.Shapes.Count-1 do
    begin
      if Keys<>'' then
        Series.Shapes[I].Points.Visible:=Pos(' '+PolygonKey(Series.Shapes[I])+' ',Keys)>0;
      Series.ValueColor[I]:=LandColor(Series.Shapes[I]);
    end;
  finally
    Chart.AutoRepaint:=True;
    Updating:=False;
    Chart.Invalidate;
  end;
  SearchChange(nil);
end;

procedure TExplorer.Highlight(P: TTeePolygon);
  procedure PaintParts(Item: TTeePolygon; Color: TColor);
  var
    Part: TTeePolygon;
  begin
    if Item=nil then Exit;
    Series.ValueColor[Item.Index]:=Color;
    for Part in Item.Siblings do
      Series.ValueColor[Part.Index]:=Color;
  end;
begin
  Chart.AutoRepaint:=False;
  try
    if Selected<>nil then PaintParts(Selected,LandColor(Selected));
    Selected:=P;
    ZoomButton.Enabled:=P<>nil;
    CopyButton.Enabled:=P<>nil;
    PaintParts(P,Accent);
    if P=nil then
    begin
      if Series.Map=wmWorld then
        Detail.Caption:='En blau, països amb mapa. Fes doble clic per obrir-los.'
      else if Series.Map in [Low(TDetailMap)..High(TDetailMap)] then
        Detail.Caption:='Amplia el mapa abans de clicar zones petites o fes doble clic a la llista.'
      else
        Detail.Caption:='Tria una entitat o fes clic al mapa. Arrossega per ampliar.';
    end
    else if Series.Map=wmWorld then
    begin
      if Destination(P)=wmWorld then
        Detail.Caption:=Description(P)+'   |   Sense mapa propi'
      else
        Detail.Caption:=Description(P)+'   |   Doble clic per obrir '+Titles[Destination(P)];
    end
    else
      Detail.Caption:=Description(P)+'   |   Índex '+IntToStr(P.Index)+
        '   |   Parts '+IntToStr(1+Length(P.Siblings));
  finally
    Chart.AutoRepaint:=True;
    Chart.Invalidate;
  end;
end;

procedure TExplorer.SearchChange(Sender: TObject);
var
  I, Total, Best, Available: Integer;
  P: TTeePolygon;
  Query, S, ISO: string;
  Target: TWorldMap;
begin
  if Updating then Exit;
  Query:=Trim(Search.Text);
  ISO:='';
  if TWorldSeries.IsWorldMap(Series.Map) then ISO:=CountryAlpha2(Query);
  Total:=0;
  Available:=0;
  Best:=0;
  Entities.Items.BeginUpdate;
  try
    Entities.Clear;
    for I:=0 to Series.Shapes.Count-1 do
    begin
      P:=Series.Shapes[I];
      if (P.ParentShape<>nil) or not P.Points.Visible then Continue;
      Inc(Total);
      if Series.Map=wmWorld then
      begin
        if Destination(P)<>wmWorld then Inc(Available)
        else if AvailableOnly.Checked then Continue;
      end;
      S:=Description(P);
      if Matches(S,Query) or ((ISO<>'') and SameText(ISO,P.Code)) then
      begin
        if SameText(Query,P.Code) or SameText(Query,P.Text) or
           ((ISO<>'') and SameText(ISO,P.Code)) then
          Best:=Entities.Items.Count;
        if (Destination(P)<>wmWorld) or (Children(Series.Map,PolygonKey(P),Target)<>'') then S:='→  '+S;
        Entities.Items.AddObject(S,P);
      end;
    end;
  finally
    Entities.Items.EndUpdate;
  end;
  ExportButton.Enabled:=Entities.Count>0;
  if Series.Map=wmWorld then
    CountLabel.Caption:=Format('%d de %d  ·  %d amb mapa',[Entities.Count,Total,Available])
  else
    CountLabel.Caption:=Format('%d de %d entitats',[Entities.Count,Total]);
  if (Query<>'') and (Entities.Count>0) then
    Entities.ItemIndex:=Best;
  EntitiesClick(nil);
end;

procedure TExplorer.EntitiesClick(Sender: TObject);
begin
  if Updating then Exit;
  if Entities.ItemIndex<0 then
    Highlight(nil)
  else
    Highlight(TTeePolygon(Entities.Items.Objects[Entities.ItemIndex]));
end;

procedure TExplorer.PointerDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  Pressed:=Point(X,Y);
  DoublePressed:=(Button=mbLeft) and (ssDouble in Shift);
end;

procedure TExplorer.PointerUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
  P: TTeePolygon;
begin
  if (Button<>mbLeft) or (Abs(X-Pressed.X)>3) or (Abs(Y-Pressed.Y)>3) then Exit;
  if DoublePressed then Chart.Update;
  I:=Series.Clicked(X,Y);
  if I<0 then Exit;
  P:=Series.Shapes[I];
  if P.ParentShape<>nil then P:=P.ParentShape;
  if (Keys='') and IsCatalonia(P) then
  begin
    Navigate(wmCataloniaVegueries);
    Exit;
  end;
  if Entities.Items.IndexOfObject(P)<0 then Search.Clear;
  Entities.ItemIndex:=Entities.Items.IndexOfObject(P);
  Highlight(P);
  if DoublePressed then EntitiesDblClick(nil);
end;

procedure TExplorer.ClearButtonClick(Sender: TObject);
begin
  Search.Clear;
  Entities.ItemIndex:=-1;
  Highlight(nil);
  Search.SetFocus;
end;

procedure TExplorer.ZoomButtonClick(Sender: TObject);
var
  Part: TTeePolygon;
  R, Area: TRect;
  Scale: Double;
  X, Y, W, H: Integer;
begin
  if Selected=nil then Exit;
  Chart.UndoZoom;
  Chart.Repaint;
  Area:=Chart.ChartRect;
  if (Area.Width<=0) or (Area.Height<=0) then Exit;
  R:=Selected.Bounds;
  for Part in Selected.Siblings do R:=TRect.Union(R,Part.Bounds);
  Scale:=1.15*Max(Max(2,R.Width)/Area.Width,Max(2,R.Height)/Area.Height);
  if Scale>=1 then Exit;
  X:=(R.Left+R.Right) div 2;
  Y:=(R.Top+R.Bottom) div 2;
  W:=Max(4,Round(Scale*Area.Width/2));
  H:=Max(4,Round(Scale*Area.Height/2));
  Chart.ZoomRect(Rect(X-W,Y-H,X+W,Y+H));
end;

procedure TExplorer.CopyButtonClick(Sender: TObject);
begin
  if Selected<>nil then Clipboard.AsText:=Description(Selected);
end;

procedure TExplorer.ExportButtonClick(Sender: TObject);
var
  Dialog: TSaveDialog;
  Rows: TStringList;
  I: Integer;
  P: TTeePolygon;
  A3, Numeric: string;

  function Field(const Value: string): string;
  begin
    Result:='"'+StringReplace(Value,'"','""',[rfReplaceAll])+'"';
  end;

begin
  Dialog:=TSaveDialog.Create(Self);
  try
    Dialog.DefaultExt:='csv';
    Dialog.Filter:='CSV (*.csv)|*.csv';
    Dialog.Options:=Dialog.Options+[ofOverwritePrompt];
    Dialog.FileName:='MapExplorer.csv';
    if not Dialog.Execute then Exit;
    Rows:=TStringList.Create;
    try
      Rows.Add('Mapa,Nom,Codi,ISO3,Numeric,Index,Parts');
      A3:='';
      Numeric:='';
      for I:=0 to Entities.Count-1 do
      begin
        P:=TTeePolygon(Entities.Items.Objects[I]);
        if TWorldSeries.IsWorldMap(Series.Map) then
        begin
          A3:=CountryAlpha3(P.Code);
          Numeric:=CountryNumeric(P.Code);
        end;
        Rows.Add(Format('%s,%s,%s,%s,%s,%d,%d',[Field(Maps.Text),Field(P.Text),
          Field(P.Code),Field(A3),Field(Numeric),P.Index,1+Length(P.Siblings)]));
      end;
      Rows.SaveToFile(Dialog.FileName,TEncoding.UTF8);
    finally
      Rows.Free;
    end;
  finally
    Dialog.Free;
  end;
end;

procedure TExplorer.ResetButtonClick(Sender: TObject);
begin
  Chart.UndoZoom;
end;

end.
