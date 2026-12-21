unit MapExplorerForm;

interface

uses
  System.Classes, System.SysUtils, System.Types,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics,
  Vcl.ComCtrls, Vcl.Grids, BI.DataItem,
  VCLTee.TeeTools, VCLTee.TeEngine, VCLTee.Chart, VCLTee.TeeMapSeries, VCLTee.TeeWorldSeries;

type
  TLevel = record
    Map: TWorldMap;
    Country, Filter, Query, Selection, Keys, ParentKey, Path: string;
  end;

  TExplorer = class(TForm)
    Pages: TPageControl;
    MapTab, GeoTab: TTabSheet;
    GeoBar: TPanel;
    GeoGrid: TDrawGrid;
    GeoInfo: TLabel;
    GeoSearch: TEdit;
    GeoTables: TComboBox;
    Sidebar, View, Detail: TPanel;
    Heading, MapLabel, SearchLabel, CountLabel: TLabel;
    Maps, Language: TComboBox;
    MapFilter: TEdit;
    ZoomButton, CopyButton, ExportButton: TButton;
    Search: TEdit;
    Entities: TListBox;
    ClearButton, ResetButton: TButton;
    Toolbar: TPanel;
    BackButton, WorldButton, SpainButton: TButton;
    Borders, AvailableOnly: TCheckBox;
    procedure LanguageChange(Sender: TObject);
    procedure PagesChange(Sender: TObject);
    procedure GeoTableChange(Sender: TObject);
    procedure GeoDrawCell(Sender: TObject; ACol, ARow: Integer; Rect: TRect; State: TGridDrawState);
    procedure GeoSelectCell(Sender: TObject; ACol, ARow: Integer; var CanSelect: Boolean);
    procedure GeoClick(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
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
    InsetBounds: TRectF;
    Titles: array[TWorldMap] of string;
    Chart: TChart;
    Series: TWorldSeries;
    MapTip: TMarksTipTool;
    Selected: TTeePolygon;
    Pressed: TPoint;
    Updating, DoublePressed, Filtered: Boolean;
    Geo, GeoTable, Features: TDataItem;
    GeoRows: TArray<Integer>;
    GeoLinks: TArray<TTeePolygon>;
    GeoBusy: Boolean;
    function Local(const English, Catalan: string): string;
    procedure LoadGeo;
    function CurrentTable: TDataItem;
    function GeoKey(const Value: string): string;
    procedure SyncGeo;
    procedure ClearLevels;
    function DrillDown: Boolean;
    procedure PositionCanaries;
    procedure PositionPortugueseIslands;
    procedure PositionOverseasFrance;
    procedure DrawInsetFrame(Sender: TObject);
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

uses BI.DataSource, BI.Persist, System.Generics.Collections, Winapi.Windows, System.Math, Vcl.Clipbrd, Vcl.Dialogs;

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

procedure TExplorer.FormDestroy(Sender: TObject);
begin
  GeoTable:=nil;
  Geo.Free;
end;

procedure TExplorer.LoadGeo;
var
  Folder, Base, Previous: string;
  Country, Table: TDataItem;
  Names: TStringList;
begin
  if Geo<>nil then Exit;
  Folder:=ExtractFileDir(ParamStr(0));
  Base:=IncludeTrailingPathDelimiter(Folder)+'Geo';
  if not FileExists(Base+'.bi') then
  begin
    repeat
      Base:=IncludeTrailingPathDelimiter(Folder)+'sampledata\Geo';
      if FileExists(Base+'.bi') then Break;
      Previous:=Folder;
      Folder:=ExtractFileDir(Folder);
    until Previous=Folder;
  end;

  if not FileExists(Base+'.bi') then
    raise Exception.Create(Local('Geo.bi not found. Place Geo.bi and Geo.databi next to MapExplorer.exe.','No es troba Geo.bi. Copieu Geo.bi i Geo.databi al costat de MapExplorer.exe.'));
  Geo:=TPersistence.Load(Base+'.bi');
  try
    TDataPersistence.Load(Base+'.databi',Geo,False);
    Names:=TStringList.Create;
    try
      Names.Sorted:=True;
      for Country in Geo['Entities'].Items.AsArray do
        for Table in Country.Items.AsArray do
          Names.AddObject(Country.Name+' / '+Table.Name,Table);
      GeoTables.Items.Clear;
      GeoTables.Items.Add(Local('Map selection','Selecció del mapa'));
      GeoTables.Items.AddObject('Countries',Geo['Countries']);
      GeoTables.Items.AddObject('Continents',Geo['Continents']);
      Features:=Geo.Items.Find('MapFeatures');
      if Features<>nil then GeoTables.Items.AddObject('MapFeatures',Features);
      GeoTables.Items.AddStrings(Names);
      GeoTables.ItemIndex:=0;
    finally
      Names.Free;
    end;
  except
    GeoTables.Clear;
    FreeAndNil(Geo);
    raise;
  end;
end;

function TExplorer.CurrentTable: TDataItem;
var
  Country, Level: string;
begin
  if TWorldSeries.IsWorldMap(Series.Map) then Exit(Geo['Countries']);
  if Series.Map in RegionalMapSet then
  begin
    Country:=RegionalInfo(Series.Map).Country;
    Level:=RegionalInfo(Series.Map).Level;
  end
  else
  begin
    case Series.Map of
      wmCatalonia: begin Country:='Catalonia'; Level:='Municipis'; end;
      wmSpain: begin Country:='Spain'; Level:='Provinces'; end;
      wmGermany: begin Country:='Germany'; Level:='Districts'; end;
      wmFrance: begin Country:='France'; Level:='Departements'; end;
      wmJapan: begin Country:='Japan'; Level:='Prefectures'; end;
      wmUK: begin Country:='UK'; Level:='Counties'; end;
      wmUSA,wmUSAHawaiiAlaska: begin Country:='USA'; Level:='States'; end;
      wmUSACounties,wmUSAAlaskaCounties: begin Country:='USA'; Level:='Counties'; end;
      wmAustraliaStates: begin Country:='Australia'; Level:='Lands'; end;
      wmAustraliaCounties: begin Country:='Australia'; Level:='MapAreas'; end;
      wmChinaProvinces: begin Country:='China'; Level:='Provinces'; end;
      wmChina: begin Country:='China'; Level:='Prefectures'; end;
    else
      Exit(nil);
    end;
  end;
  Result:=Geo['Entities'].Items.Find(Country);
  if Result<>nil then Result:=Result.Items.Find(Level);
end;

function TExplorer.GeoKey(const Value: string): string;
begin
  Result:=UpperCase(Value);
  if Result='_KO' then Result:='XK';
  if Series.Map in [wmSpain,wmUSACounties,wmUSAAlaskaCounties] then
    while (Length(Result)>1) and (Result[1]='0') do Delete(Result,1,1);
end;

procedure TExplorer.SyncGeo;
var I: Integer;
begin
  if GeoBusy or (Pages.ActivePage<>GeoTab) or (GeoTables.ItemIndex<>0) then Exit;
  GeoBusy:=True;
  try
    for I:=0 to High(GeoLinks) do
      if (Selected<>nil) and (GeoLinks[I]=Selected) then
      begin
        GeoGrid.Row:=I+1;
        Exit;
      end;
    GeoGrid.Invalidate;
  finally
    GeoBusy:=False;
  end;
end;

procedure TExplorer.PagesChange(Sender: TObject);
begin
  if Pages.ActivePage=GeoTab then
  begin
    MapTip.HideHint;
    try
      LoadGeo;
      GeoTableChange(nil);
    except
      on E:Exception do
      begin
        GeoGrid.Visible:=False;
        GeoInfo.Caption:=E.Message;
        GeoInfo.Hint:=E.Message;
        GeoInfo.ShowHint:=True;
      end;
    end;
  end;
end;

procedure TExplorer.GeoTableChange(Sender: TObject);
var
  Links: TDictionary<string,Integer>;
  ID, Field, Source: TDataItem;
  I, N, J, R, Total, Missing, SourceRow: Integer;
  P: TTeePolygon;
  Linked, Found: Boolean;
  Query, Key, Title: string;
begin
  if GeoBusy or (Geo=nil) or (Pages.ActivePage<>GeoTab) then Exit;
  GeoBusy:=True;
  Links:=TDictionary<string,Integer>.Create;
  try
    if Sender=GeoTables then GeoSearch.Clear;
    Query:=Trim(GeoSearch.Text);
    Linked:=GeoTables.ItemIndex=0;
    GeoGrid.Visible:=False;
    GeoRows:=nil;
    GeoLinks:=nil;
    if Linked then
    begin
      GeoTable:=CurrentTable;
      if not Maps.Enabled or (GeoTable=nil) then
      begin
        GeoInfo.Caption:=Local('Choose a Geo table from the list.','Trieu una taula de Geo al desplegable.');
        Exit;
      end;
      Title:=GeoTable.Parent.Name+' / '+GeoTable.Name;
    end
    else
    begin
      GeoTable:=TDataItem(GeoTables.Items.Objects[GeoTables.ItemIndex]);
      Title:=GeoTables.Text;
    end;

    if Linked then
    begin
      if TWorldSeries.IsWorldMap(Series.Map) then ID:=GeoTable['ISO-3166-A2']
      else case Series.Map of
        wmChinaProvinces,wmAustraliaStates: ID:=GeoTable['ISO'];
        wmUSACounties,wmUSAAlaskaCounties: ID:=GeoTable['FIPS'];
        wmChina: ID:=GeoTable['Name'];
      else
        ID:=GeoTable.Items.Find('ID');
      end;
      if ID<>nil then
        for I:=0 to GeoTable.Count-1 do
        begin
          Key:=GeoKey(ID.DataToString(I));
          if TWorldSeries.IsWorldMap(Series.Map) and (Key='') then
            Key:='NAME:'+UpperCase(GeoTable['Name'].DataToString(I))
          else if (Series.Map=wmChina) and
             ((Key='YULIN DIQU') or (Key='SHENGZHIXIA XINGZHENGDANWEI')) then
            Key:=Key+'/'+GeoTable['Province'].DataToString(I);
          if Key<>'' then
            if not Links.TryAdd(Key,I) then Links[Key]:=-1;
        end;
      // A world polygon can describe a geographic feature without being a country.
      if TWorldSeries.IsWorldMap(Series.Map) and (Features<>nil) then
        for I:=0 to Features.Count-1 do
          Links.TryAdd('NAME:'+UpperCase(Features['Name'].DataToString(I)),GeoTable.Count+I);
      Total:=Entities.Count;
    end
    else Total:=GeoTable.Count;

    SetLength(GeoRows,Total);
    SetLength(GeoLinks,Total);
    N:=0;
    Missing:=0;
    for I:=0 to Total-1 do
    begin
      P:=nil;
      R:=I;
      if Linked then
      begin
        P:=TTeePolygon(Entities.Items.Objects[I]);
        Key:=GeoKey(P.Code);
        if TWorldSeries.IsWorldMap(Series.Map) and (Key='') then
        begin
          Key:='NAME:'+UpperCase(P.Text);
          if P.Text='Ashmore and Cartier Islands' then
            Key:=Key+' EXTERNAL TERRITORY OF AUSTRALIA';
        end
        else if Series.Map=wmAustraliaCounties then Key:='MAP-AU-'+IntToStr(P.Index)
        else if Series.Map=wmChina then
        begin
          Key:=GeoKey(P.Text);
          // The legacy layer lacks codes. Separate homonyms by their geographic location.
          if Key='YULIN DIQU' then
          begin
            if P.Points.MinYValue<30 then Key:=Key+'/CN-45' else Key:=Key+'/CN-61';
          end
          else if Key='SHENGZHIXIA XINGZHENGDANWEI' then
          begin
            if P.Points.MinXValue<100 then Key:=Key+'/CN-65' else Key:=Key+'/CN-42';
          end;
        end;
        if not Links.TryGetValue(Key,R) then R:=-1;
        if (Series.Map=wmAustraliaCounties) and (R>=0) and
           (GeoTable['Name'].DataToString(R)<>P.Text) then R:=-1;
      end;
      if Query<>'' then
      begin
        Found:=Linked and Matches(Entities.Items[I],Query);
        if R<0 then Found:=Found or Matches(Local('No record','Sense registre'),Query);
        if not Found and (R>=0) then
        begin
          Source:=GeoTable;
          SourceRow:=R;
          if R>=GeoTable.Count then
          begin
            Source:=Features;
            Dec(SourceRow,GeoTable.Count);
          end;
          for Field in Source.Items.AsArray do
            if Matches(Field.DataToString(SourceRow),Query) then
            begin
              Found:=True;
              Break;
            end;
        end;
        if not Found then Continue;
      end;
      if R<0 then Inc(Missing);
      GeoRows[N]:=R;
      GeoLinks[N]:=P;
      Inc(N);
    end;
    SetLength(GeoRows,N);
    SetLength(GeoLinks,N);
    GeoInfo.Caption:=Format(Local('%s    ·    %d of %d','%s    ·    %d de %d'),[Title,N,Total]);
    if Missing>0 then
      GeoInfo.Caption:=GeoInfo.Caption+Format(Local('    ·    %d without a Geo match','    ·    %d sense correspondència a Geo'),[Missing]);
    GeoInfo.Hint:=GeoInfo.Caption;
    GeoInfo.ShowHint:=True;
    if N=0 then Exit;
    GeoGrid.ColCount:=Length(GeoTable.Items.AsArray)+Ord(Linked);
    GeoGrid.RowCount:=N+1;
    GeoGrid.Row:=1;
    GeoGrid.TopRow:=1;
    if Linked then GeoGrid.ColWidths[0]:=ScaleValue(230);
    for J:=Ord(Linked) to GeoGrid.ColCount-1 do
    begin
      Field:=GeoTable.Items.AsArray[J-Ord(Linked)];
      GeoGrid.ColWidths[J]:=ScaleValue(140);
      if Field.Name='ID' then GeoGrid.ColWidths[J]:=ScaleValue(105)
      else if Field.Kind=dkText then GeoGrid.ColWidths[J]:=ScaleValue(215);
    end;
    GeoGrid.Visible:=True;
    GeoGrid.Invalidate;
  finally
    Links.Free;
    GeoBusy:=False;
  end;
  SyncGeo;
end;

procedure TExplorer.GeoDrawCell(Sender: TObject; ACol, ARow: Integer;
  Rect: TRect; State: TGridDrawState);
var
  Field: TDataItem;
  S: string;
begin
  if (GeoTable=nil) or GeoBusy or (ARow>Length(GeoRows)) or
     (ARow>Length(GeoLinks)) then Exit;
  if GeoTables.ItemIndex=0 then Dec(ACol);
  if ACol<0 then
  begin
    if ARow=0 then S:=Local('Map','Mapa')
    else S:=Description(GeoLinks[ARow-1]);
  end
  else
  begin
    Field:=GeoTable.Items.AsArray[ACol];
    if ARow=0 then S:=Field.Name
    else if GeoRows[ARow-1]<0 then
    begin
      if ACol=0 then S:=Local('No record','Sense registre') else S:='';
    end
    else if GeoRows[ARow-1]>=GeoTable.Count then
    begin
      if Field.Name='Name' then
        S:=Features['Name'].DataToString(GeoRows[ARow-1]-GeoTable.Count)+
          Local(' (map feature)',' (element cartogràfic)')
      else S:='';
    end
    else S:=Field.DataToString(GeoRows[ARow-1]);
  end;
  with GeoGrid.Canvas do
  begin
    Font.Assign(GeoGrid.Font);
    if ARow=0 then
    begin
      Brush.Color:=$00452D20;
      Font.Color:=clWhite;
      Font.Style:=[fsBold];
    end
    else if gdSelected in State then Brush.Color:=$00CCE7FF
    else if Odd(ARow) then Brush.Color:=clWhite
    else Brush.Color:=$00F8F5F2;
    FillRect(Rect);
    Inc(Rect.Left,7);
    Dec(Rect.Right,4);
    Winapi.Windows.DrawText(Handle,PChar(S),Length(S),Rect,DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
end;

procedure TExplorer.GeoSelectCell(Sender: TObject; ACol, ARow: Integer;
  var CanSelect: Boolean);
var P: TTeePolygon;
begin
  if GeoBusy or (ARow<1) or (ARow>Length(GeoLinks)) then Exit;
  P:=GeoLinks[ARow-1];
  if P=nil then Exit;
  GeoBusy:=True;
  try
    Entities.ItemIndex:=Entities.Items.IndexOfObject(P);
    Highlight(P);
  finally
    GeoBusy:=False;
  end;
end;


procedure TExplorer.GeoClick(Sender: TObject);
var Allow: Boolean;
begin
  Allow:=True;
  GeoSelectCell(Sender,GeoGrid.Col,GeoGrid.Row,Allow);
end;

function TExplorer.Local(const English, Catalan: string): string;
begin
  if Language.ItemIndex=1 then Result:=Catalan else Result:=English;
end;

procedure TExplorer.LanguageChange(Sender: TObject);
var
  P: TTeePolygon;
  I: Integer;
begin
  Caption:=Local('TeeChart  /  Regional maps','TeeChart  /  Mapes territorials');
  Heading.Caption:=Local('Map Explorer','Explorador de mapes');
  MapLabel.Caption:=Local('&Map','&Mapa');
  SearchLabel.Caption:=Local('&Entity','&Entitat');
  MapFilter.TextHint:=Local('Filter maps by name or code','Filtra els mapes per nom o codi');
  Search.TextHint:=Local('Search by name or code','Cerca per nom o codi');
  ZoomButton.Caption:=Local('&Zoom','&Amplia');
  CopyButton.Caption:=Local('&Copy','&Copia');
  ClearButton.Caption:=Local('C&lear','&Neteja');
  ResetButton.Caption:=Local('&Reset zoom','&Restableix zoom');
  WorldButton.Caption:=Local('Back to &World','Torna al &món');
  Borders.Caption:=Local('&Borders','C&ontorns');
  BackButton.Caption:=Local('&Previous level','Nivell &anterior');
  SpainButton.Caption:=Local('Back to &Spain','Torna a &Espanya');
  AvailableOnly.Caption:=Local('Only countries with maps','Només països amb mapa');
  MapTab.Caption:=Local('Map','Mapa');
  GeoSearch.TextHint:=Local('Search all columns','Cerca a qualsevol columna');
  if Series=nil then Exit;
  Titles[wmCatalonia]:=Local('Catalonia Municipalities','Catalonia Municipis');
  I:=Maps.Items.IndexOfObject(TObject(Ord(wmCatalonia)));
  if I>=0 then
  begin
    Maps.Items.Delete(I);
    Maps.Items.AddObject(Titles[wmCatalonia],TObject(Ord(wmCatalonia)));
    Maps.ItemIndex:=Maps.Items.IndexOfObject(TObject(Ord(Series.Map)));
    if Series.Map=wmCatalonia then
      if Path='' then Chart.Title.Text.Text:=Maps.Text
      else Chart.Title.Text.Text:=Path+' / '+Maps.Text;
  end;
  if GeoTables.Items.Count>0 then
  begin
    I:=GeoTables.ItemIndex;
    GeoTables.Items[0]:=Local('Map selection','Selecció del mapa');
    GeoTables.ItemIndex:=I;
  end;
  if Maps.Enabled then
  begin
    P:=Selected;
    SearchChange(nil);
    if P<>nil then
    begin
      Entities.ItemIndex:=Entities.Items.IndexOfObject(P);
      Highlight(P);
    end;
  end
  else CountLabel.Caption:=Local('No matching maps','Cap mapa trobat');
  PagesChange(nil);
end;

procedure TExplorer.FormCreate(Sender: TObject);
var
  I: Integer;
  M: TWorldMap;
  Title: string;
begin
  LanguageChange(nil);
  Chart:=TChart.Create(Self);
  Chart.Parent:=MapTab;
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
  Chart.OnAfterDraw:=DrawInsetFrame;
  Chart.OnMouseDown:=PointerDown;
  Chart.OnMouseUp:=PointerUp;

  Series:=TWorldSeries.Create(Chart);
  Series.ParentChart:=Chart;
  Series.Pen.Visible:=Borders.Checked;
  Series.UsePalette:=False;
  Series.UseColorRange:=False;
  Series.Marks.Visible:=False;
  Series.Cursor:=crHandPoint;
  MapTip:=TMarksTipTool.Create(Chart);
  MapTip.ParentChart:=Chart;
  MapTip.Series:=Series;
  MapTip.Style:=smsLabel;

  for M:=Low(TWorldMap) to High(TWorldMap) do
  begin
    Title:=Local('Map ','Mapa ')+IntToStr(Ord(M));
    for I:=0 to TeeSeriesTypes.Count-1 do
      with TeeSeriesTypes[I] do
        if (SeriesClass=TWorldSeries) and (SubIndex=Ord(M)) then
        begin
          Title:=Description^;
          Break;
        end;
    if M=wmCatalonia then Title:=Local('Catalonia Municipalities','Catalonia Municipis');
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
  if Code='gb' then Exit(wmUKNUTS);
  if Code='fr' then Exit(wmFranceRegions);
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
    // Philippine child P-codes start with the parent code and a dot.
    wmPhilippinesProvinces:
      begin
        Target:=wmPhilippinesMunicipalities;
        Result:=Key+'.';
      end;
    wmPhilippinesMunicipalities:
      begin
        Target:=wmPhilippinesBarangays;
        Result:=Key+'.';
      end;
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
    if Target in [wmPhilippinesMunicipalities,wmPhilippinesBarangays] then
      Keys:=ChildKeys
    else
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
    GeoLinks:=nil;
    GeoTableChange(nil);
    Highlight(nil);
    CountLabel.Caption:=Local('No matching maps','Cap mapa trobat');
    ExportButton.Enabled:=False;
  end;
end;

function TExplorer.Description(P: TTeePolygon): string;
var
  ISO: string;
begin
  Result:=P.Text;
  if Result='' then
    Result:=Local('Polygon ','Polígon ')+IntToStr(P.Index);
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

procedure TExplorer.PositionPortugueseIslands;
var
  I: Integer;
  P: TTeePolygon;
  X: Double;
begin
  // Use each ring's location because the regions layer combines both archipelagos.
  InsetBounds:=RectF(-13.25,37.05,-10,41.75);
  for I:=0 to Series.Shapes.Count-1 do
  begin
    P:=Series.Shapes[I];
    X:=P.Points.MinXValue;
    if X>=-14 then Continue;
    if X < -22 then
    begin
      P.Offset.Y:=2;
      if X < -30 then P.Offset.X:=18.2
      else if X < -26 then P.Offset.X:=16.4
      else P.Offset.X:=14.6;
    end
    else
    begin
      P.Offset.X:=4.6;
      if P.Points.MinYValue<31 then P.Offset.Y:=7.1
      else P.Offset.Y:=4.9;
    end;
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
  InsetBounds:=RectF(180,90,-180,-90);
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
    InsetBounds.Left:=Min(InsetBounds.Left,P.Points.MinXValue+DX);
    InsetBounds.Right:=Max(InsetBounds.Right,P.Points.MaxXValue+DX);
    InsetBounds.Top:=Min(InsetBounds.Top,P.Points.MinYValue+DY);
    InsetBounds.Bottom:=Max(InsetBounds.Bottom,P.Points.MaxYValue+DY);
  end;
end;

procedure TExplorer.PositionOverseasFrance;
var
  I: Integer;
  P: TTeePolygon;
  Code: string;
begin
  // The shifts affect only the overview, not the underlying longitude and latitude.
  InsetBounds:=RectF(-5.8,40.5,-2.4,45.8);
  for I:=0 to Series.Shapes.Count-1 do
  begin
    P:=Series.Shapes[I];
    Code:=P.Code;
    if Series.Map=wmFranceMunicipalities then
    begin
      if Copy(Code,1,2)<>'97' then Continue;
      Code:=Copy(Code,3,1);
    end;
    if Code='1' then
    begin P.Offset.X:=56.1; P.Offset.Y:=24.9; end
    else if Code='2' then
    begin P.Offset.X:=56.6; P.Offset.Y:=26.4; end
    else if Code='3' then
    begin P.Offset.X:=49; P.Offset.Y:=40; end
    else if Code='4' then
    begin P.Offset.X:=-59; P.Offset.Y:=62.2; end
    else if Code='6' then
    begin P.Offset.X:=-47.9; P.Offset.Y:=53.9; end;
  end;
end;

procedure TExplorer.DrawInsetFrame(Sender: TObject);
var
  R: TRect;
  Pad, H: Integer;
  CaptionText: string;
begin
  if (Series=nil) or InsetBounds.IsEmpty then Exit;
  if Series.Map in [wmFranceRegions,wmFranceMunicipalities] then
    CaptionText:=Local('Overseas','Ultramar')
  else if Series.Map in [wmPortugalDistricts,wmPortugalMunicipalities,wmPortugalRegions,wmPortugalParishes] then
    CaptionText:=Local('Azores / Madeira','Açores / Madeira')
  else CaptionText:=Local('Canary Islands','Canàries');
  R:=Rect(Series.CalcXPosValue(InsetBounds.Left),Series.CalcYPosValue(InsetBounds.Bottom),
          Series.CalcXPosValue(InsetBounds.Right),Series.CalcYPosValue(InsetBounds.Top));
  Pad:=ScaleValue(6);
  R.Inflate(Pad,Pad);
  with Chart.Canvas do
  begin
    Font.Name:='Segoe UI';
    Font.Size:=9;
    Font.Color:=$00634931;
    H:=TextHeight(CaptionText);
    Dec(R.Top,H+Pad);
    ClipRectangle(Chart.ChartBounds);
    try
      Brush.Style:=bsClear;
      Pen.Style:=psSolid;
      Pen.Width:=1;
      Pen.Color:=$00B8A99A;
      Rectangle(R);
      TextOut(R.Left+Pad,R.Top+Pad div 2,CaptionText);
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
  MapTip.HideHint;
  Chart.Cursor:=crDefault;
  if Sender=Maps then ClearLevels;
  Updating:=True;
  Chart.AutoRepaint:=False;
  try
    GeoLinks:=nil;
    if Geo<>nil then
    begin
      GeoBusy:=True;
      GeoTables.ItemIndex:=0;
      GeoSearch.Clear;
      GeoBusy:=False;
    end;
    Selected:=nil;
    Entities.Clear;
    Search.Clear;
    Chart.UndoZoom;
    if Filtered and (Series.Map=TWorldMap(NativeInt(Maps.Items.Objects[Maps.ItemIndex]))) then
      Series.ReloadMap
    else
      Series.Map:=TWorldMap(NativeInt(Maps.Items.Objects[Maps.ItemIndex]));
    InsetBounds:=TRectF.Empty;
    if (Keys='') and (Series.Map in [wmFranceRegions,wmFranceMunicipalities]) then
      PositionOverseasFrance;
    if (Keys='') and (Series.Map in [wmPortugalDistricts,wmPortugalMunicipalities,wmPortugalRegions,wmPortugalParishes]) then
      PositionPortugueseIslands;
    if Series.Map in [wmSpain,wmSpainRegions,wmSpainMunicipalities] then
    begin
      SpainLevel:=Series.Map;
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
        if Series.Map in [wmPhilippinesMunicipalities,wmPhilippinesBarangays] then
          Series.Shapes[I].Points.Visible:=PolygonKey(Series.Shapes[I]).StartsWith(Keys)
        else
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
    SyncGeo;
    ZoomButton.Enabled:=P<>nil;
    CopyButton.Enabled:=P<>nil;
    PaintParts(P,Accent);
    if P=nil then
    begin
      if Series.Map=wmWorld then
        Detail.Caption:=Local('Countries with maps are blue. Double-click to open one.','En blau, països amb mapa. Fes doble clic per obrir-los.')
      else if Series.Map in [Low(TDetailMap)..High(TDetailMap)] then
        Detail.Caption:=Local('Zoom in to select small areas or double-click a list entry.','Amplia el mapa abans de clicar zones petites o fes doble clic a la llista.')
      else
        Detail.Caption:=Local('Select an entity or click the map. Drag to zoom in.','Tria una entitat o fes clic al mapa. Arrossega per ampliar.');
    end
    else if Series.Map=wmWorld then
    begin
      if Destination(P)=wmWorld then
        Detail.Caption:=Description(P)+Local('   |   No map available','   |   Sense mapa propi')
      else
        Detail.Caption:=Description(P)+Local('   |   Double-click to open ','   |   Doble clic per obrir ')+Titles[Destination(P)];
    end
    else
      Detail.Caption:=Description(P)+Local('   |   Index ','   |   Índex ')+IntToStr(P.Index)+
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
    CountLabel.Caption:=Format(Local('%d of %d  ·  %d with maps','%d de %d  ·  %d amb mapa'),[Entities.Count,Total,Available])
  else
    CountLabel.Caption:=Format(Local('%d of %d entities','%d de %d entitats'),[Entities.Count,Total]);
  if (Query<>'') and (Entities.Count>0) then
    Entities.ItemIndex:=Best;
  GeoTableChange(nil);
  EntitiesClick(nil);
end;

procedure TExplorer.EntitiesClick(Sender: TObject);
begin
  if Updating then Exit;
  if (Sender=Entities) and (Geo<>nil) and
     ((GeoTables.ItemIndex>0) or (GeoSearch.Text<>'')) then
  begin
    GeoTables.ItemIndex:=0;
    GeoSearch.Clear;
    GeoTableChange(GeoTables);
  end;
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
  // Hover can invalidate the buffered chart before a click.
  Chart.Update;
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
  Pages.ActivePage:=MapTab;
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
      Rows.Add(Local('Map,Name,Code,ISO3,Numeric,Index,Parts','Mapa,Nom,Codi,ISO3,Numeric,Index,Parts'));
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
