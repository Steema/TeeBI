{*********************************************}
{  TeeBI Software Library                     }
{  TChart Geographic Maps                     }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
{$IFNDEF BI_FMX_WRAPPER}
unit VCLBI.Chart.Geo;
{$ENDIF}

interface

uses
  {$IFDEF FMX}
  FMXBI.Chart.Plugin, FMXTee.Series.World,
  {$ELSE}
  VCLBI.Chart.Plugin, VCLTee.TeeWorldSeries,
  {$ENDIF}

  BI.DataItem;

type
  TGeoContext=record
  public
    Map : TWorldMap;
    EntityItem : TDataItem;
    ByCode,
    IsMulti : Boolean;
  end;

  TGeoChart=record
  private
    class function AreEntities(const Text:TDataItem; out AContext:TGeoContext):Boolean; static;
  public
    class procedure AddPointBackground(const AChart:TBITChart); static;
    class function CanReuse(const AChart:TBITChart;
                            const AContext:TGeoContext):Boolean; static;

    class procedure Fill(const AChart:TBITChart;
                         const AValues,AText:TDataItem;
                         const AContext:TGeoContext); static;

    class function Guess(const X,Text:TDataItem;
                         out AContext:TGeoContext):Boolean; static;
  end;

implementation

uses
  BI.Arrays, BI.Persist, BI.Geographic, BI.Compare, BI.Expressions,
  System.SysUtils, System.Classes,

  {$IFDEF FMX}
  System.UITypes,

  {$IF CompilerVersion<26} // Cannot use FireMonkeyVersion<21 (or 21_0)
  {$DEFINE HASFMX20}
  {$ENDIF}

  {$IFNDEF HASFMX20}
  FMX.Graphics,
  {$ENDIF}

  FMXTee.Constants, FMXTee.Engine, FMXTee.Chart, FMXTee.Canvas,
  FMXTee.Import.ShapeFile, FMXTee.Series.Map, FMXTee.Editor.Series.WorldMap
  {$ELSE}

  VCL.Graphics,

  VCLTee.TeeConst, VCLTee.TeEngine, VCLTee.Chart,
  VCLTee.TeCanvas, VCLTee.TeeSHP, VCLTee.TeeMapSeries, VCLTee.TeeWorldSeriesEditor
  {$ENDIF}
  ;

{$IF (TeeVCLBuildVersionInteger >= 161005)}
{$DEFINE NEWWORLD}
{$ENDIF}

type
  TChartSeriesAccess=class(TChartSeries);
  TDataAccess=class(TDataItem);

{$IF DECLARED(TDetailMap)}
type
  TBackgroundMap=record
    Kind:TWorldMap;
    West,South,East,North,Area:Double;
  end;

var BackgroundMaps:TArray<TBackgroundMap>;

function MapCatalog:TArray<TBackgroundMap>;
var Added:TStringList;
    Kind:TWorldMap;
    Info:TRegionalMapInfo;
    Resource:string;

  procedure IncludeMap(const Map:TWorldMap; const Base:string);
  var Stream:TResourceStream;
      Header:TSHPHeader;
      Item:TBackgroundMap;
      I:Integer;
  begin
    // SHX holds the same bounds as SHP without loading the polygons.
    Stream:=TeeResourceStream(Base+'SHX');
    if Stream=nil then Exit;
    try
      if Stream.Size<SizeOf(Header) then Exit;
      Stream.ReadBuffer(Header,SizeOf(Header));
    finally
      Stream.Free;
    end;
    Item.Kind:=Map;
    Item.West:=Header.XMin;
    Item.South:=Header.YMin;
    Item.East:=Header.XMax;
    Item.North:=Header.YMax;
    Item.Area:=(Item.East-Item.West)*(Item.North-Item.South);
    if Item.Area<=0 then Exit;
    I:=Length(result);
    SetLength(result,I+1);
    while (I>0) and (result[I-1].Area>Item.Area) do
    begin
      result[I]:=result[I-1];
      Dec(I);
    end;
    result[I]:=Item;
  end;

begin
  result:=nil;
  Added:=TStringList.Create;
  try
    // Use the first published level per territory, avoiding municipal detail.
    for Kind:=Low(TWorldMap) to High(TWorldMap) do
      if Kind in RegionalMapSet then
      begin
        Info:=RegionalInfo(Kind);
        if Added.IndexOf(Info.Country)>=0 then Continue;
        Resource:='TEE'+UpperCase(StringReplace(Info.Country+Info.Level,' ','',[rfReplaceAll]));
        if Kind=wmUnitedArabEmirates then Resource:='TEEUNITEDARABEMIRATES';
        IncludeMap(Kind,Resource);
        Added.Add(Info.Country);
      end;
    IncludeMap(wmUSA,'TEEUSASTATES');
    IncludeMap(wmAustraliaStates,'TEEAUSTRALIASTATES');
    IncludeMap(wmChinaProvinces,'TEECHINAPROV');
  finally
    Added.Free;
  end;
end;
{$IFEND}

class procedure TGeoChart.AddPointBackground(const AChart:TBITChart);
{$IF DECLARED(wmCataloniaComarques)}
var Layer:TMapSeries;
    {$IF DECLARED(TDetailMap)}
    Candidate:TBackgroundMap;
    {$IFEND}
    I:Integer;
    West,East,South,North:Double;

  // Test in geographic coordinates, independently of chart size and zoom.
  function ContainsPoint(const Map:TWorldSeries; const X,Y,Tolerance:Double):Boolean;
  var Shape,I,J:Integer;
      P:TPolygonSeries;
      DX,DY,PX,PY,Len2,F:Double;
  begin
    result:=False;
    for Shape:=0 to Map.Count-1 do
    begin
      P:=Map.Shapes[Shape].Points;
      if (P.Count<3) or (X<P.XValues.MinValue-Tolerance) or (X>P.XValues.MaxValue+Tolerance) or
         (Y<P.YValues.MinValue-Tolerance) or (Y>P.YValues.MaxValue+Tolerance) then Continue;
      J:=P.Count-1;
      for I:=0 to P.Count-1 do
      begin
        if (P.YValue[I]>Y)<>(P.YValue[J]>Y) then
           if X<P.XValue[I]+(P.XValue[J]-P.XValue[I])*
                (Y-P.YValue[I])/(P.YValue[J]-P.YValue[I]) then
              result:=not result;
        if Tolerance>0 then
        begin
          DX:=P.XValue[J]-P.XValue[I];
          DY:=P.YValue[J]-P.YValue[I];
          PX:=X-P.XValue[I];
          PY:=Y-P.YValue[I];
          Len2:=DX*DX+DY*DY;
          if Len2>0 then
          begin
            F:=(PX*DX+PY*DY)/Len2;
            if F<0 then F:=0 else if F>1 then F:=1;
            if Sqr(PX-F*DX)+Sqr(PY-F*DY)<=Sqr(Tolerance) then Exit(True);
          end;
        end;
        J:=I;
      end;
    end;
  end;

  // Keep the connected parts of the background around the data. A small
  // sea gap should not separate nearby islands from the mainland.
  procedure FitBackground(const Map:TWorldSeries);
  const Gap=2.0; // degrees
  var L,B,R,T:Double;
      Keep:TArray<Boolean>;
      P:TPolygonSeries;
      I:Integer;
      Changed:Boolean;
  begin
    L:=West;
    B:=South;
    R:=East;
    T:=North;
    SetLength(Keep,Map.Count);
    repeat
      Changed:=False;
      for I:=0 to Map.Count-1 do
        if not Keep[I] then
        begin
          P:=Map.Shapes[I].Points;
          if (P.XValues.MinValue>R+Gap) or (P.XValues.MaxValue<L-Gap) or
             (P.YValues.MinValue>T+Gap) or (P.YValues.MaxValue<B-Gap) then Continue;
          Keep[I]:=True;
          Changed:=True;
          if P.XValues.MinValue<L then L:=P.XValues.MinValue;
          if P.XValues.MaxValue>R then R:=P.XValues.MaxValue;
          if P.YValues.MinValue<B then B:=P.YValues.MinValue;
          if P.YValues.MaxValue>T then T:=P.YValues.MaxValue;
        end;
    until not Changed;
    for I:=Map.Count-1 downto 0 do
      if not Keep[I] then Map.Delete(I);
  end;

  function CoversLayer(const Map:TWorldSeries):Boolean;
  var N:Integer;
      Point:TPolygonSeries;
  begin
    for N:=0 to Layer.Count-1 do
    begin
      Point:=Layer.Shapes[N].Points;
      if not ContainsPoint(Map,Point.XValue[0],Point.YValue[0],0) then
      begin
        // The simplified world coastline misses parts of coastal cities.
        // Allow up to 0.01 degrees for the backdrop only, never regional IDs.
        if not TWorldSeries.IsWorldMap(Map.Map) then Exit(False);
        if not ContainsPoint(Map,Point.XValue[0],Point.YValue[0],0.01) then Exit(False);
      end;
    end;
    result:=True;
  end;

  function TryMap(const Kind:TWorldMap; const Left,Bottom,Right,Top:Double):Boolean;
  var Map:TWorldSeries;
      N:Integer;
  begin
    result:=False;
    if (West<Left) or (East>Right) or (South<Bottom) or (North>Top) then Exit;
    Map:=TWorldSeries.CreateMap(AChart,Kind);
    try
      if not CoversLayer(Map) then
      begin
        // The conventional US map omits Alaska and Hawaii. The original
        // resource keeps them at their actual coordinates, without insets.
        if Kind<>wmUSA then Exit;
        TWorldSeries.LoadMapFromResource(Map,'TEEUSASTATESSHP','TEEUSASTATESSHX');
        if not CoversLayer(Map) then Exit;
      end;
      if Kind<>wmWorld then FitBackground(Map);
      Map.ShowInLegend:=False;
      Map.Marks.Visible:=False;
      Map.Pen.Color:={$IFDEF FMX}$FF9BAEBE{$ELSE}$BEAE9B{$ENDIF};
      for N:=0 to Map.Count-1 do
        Map.ValueColor[N]:={$IFDEF FMX}$FFE8EFF4{$ELSE}$F4EFE8{$ENDIF};
      AChart.AddSeries(Map);
      AChart.ExchangeSeries(Map,Layer);
      result:=True;
    finally
      if not result then Map.Free;
    end;
  end;

begin
  if (AChart.SeriesCount<>1) or not (AChart[0] is TMapSeries) then Exit;
  Layer:=TMapSeries(AChart[0]);
  if Layer.Count=0 then Exit;
  West:=180;
  East:=-180;
  South:=90;
  North:=-90;
  for I:=0 to Layer.Count-1 do
    with Layer.Shapes[I].Points do
    begin
      if Count<>1 then Exit;
      if (Abs(XValue[0])>180) or (Abs(YValue[0])>90) then Exit;
      if XValue[0]<West then West:=XValue[0];
      if XValue[0]>East then East:=XValue[0];
      if YValue[0]<South then South:=YValue[0];
      if YValue[0]>North then North:=YValue[0];
    end;

  // Test smaller territories first. The bounds alone never establish a match.
  {$IF DECLARED(TDetailMap)}
  for Candidate in BackgroundMaps do
    if TryMap(Candidate.Kind,Candidate.West,Candidate.South,Candidate.East,Candidate.North) then Exit;
  {$ELSE}
  if TryMap(wmCataloniaComarques,0,40,4,43) then Exit;
  if TryMap(wmSpainRegions,-19,27,5,44) then Exit;
  {$IF DECLARED(wmFranceRegions)}
  TryMap(wmFranceRegions,-6,41,10,52);
  {$IFEND}
  {$IFEND}

  // Only broaden the search for distinct locations. The rectangles reject
  // distant maps cheaply, while CoversLayer verifies the actual land areas.
  if (West=East) and (South=North) then Exit;
  if TryMap(wmEurope,-32,27,51,82) then Exit;
  if TryMap(wmCentralAmerica,-93,7,-59,28) then Exit;
  if TryMap(wmNorthAmerica,-180,14,-10,84) then Exit;
  if TryMap(wmSouthAmerica,-93,-60,-25,17) then Exit;
  if TryMap(wmAfrica,-26,-40,64,39) then Exit;
  if TryMap(wmMiddleEast,25,11,82,56) then Exit;
  if TryMap(wmAsia,19,-12,180,83) then Exit;
  if TryMap(wmAustralia,110,-56,180,1) then Exit;
  TryMap(wmWorld,-180,-90,180,90);
{$ELSE}
begin
{$IFEND}
end;

procedure FillPolygons(const ASeries:TWorldSeries; const AData,AEntity:TDataItem; const ByCode,IsMulti:Boolean);

  // Note: For "AValues.AsTable", first use a THop to investigate if AValues
  // is a "Master" of row data. If so, use "FirstNonNull" (it can only contain one value).
  // If not, then we must create multiple maps, one for each numeric Item in AValues
  function GetFirstNonNull(const AItems:TDataArray; const ARow:TInteger; out AValue:TChartValue):Boolean;
  var t : Integer;
  begin
    for t:=0 to AItems.Count-1 do
        if not AItems[t].Missing[ARow] then
        begin
          AValue:=TBITChart.GetValue(AItems[t],ARow);
          Exit(True);
        end;

    result:=False;
  end;

  procedure SetValue(const APoly:TTeePolygon; const AValue:TChartValue);
  var tmp : Integer;
  begin
    tmp:=APoly.Index;

    ASeries.ZValues.Value[tmp]:=AValue; // slower: APoly.Z:=AValue;

    {$IFNDEF FPC}
    // Speed trick
    TChartSeriesAccess(ASeries).FColors[tmp]:=clTeeColor;
    {$ELSE}
    // Slower
    ASeries.SetNull(APoly.Index,False);
    {$ENDIF}
  end;

  procedure SetPolyValue(const APoly:TTeePolygon; const AIndex:Integer);

    procedure DoSetValue(const AValue:TChartValue);
    {$IFDEF NEWWORLD}
    var tmpPolys : TTeePolygons;
        p : Integer;
    {$ENDIF}
    begin
      SetValue(APoly,AValue);

      {$IFDEF NEWWORLD}
      tmpPolys:=APoly.Siblings;

      for p:=Low(tmpPolys) to High(tmpPolys) do
          SetValue(tmpPolys[p],AValue);
      {$ENDIF}
    end;

  var tmpValue : TChartValue;
  begin
    if AData.AsTable then
    begin
      if GetFirstNonNull(AData.Items.AsArray,AIndex,tmpValue) then
         DoSetValue(tmpValue)
      else
         ASeries.SetNull(AIndex);
    end
    else
      DoSetValue(TBITChart.GetValue(AData,AIndex));
  end;

  function FindByName(const AName:String):TTeePolygon;
  var tmp : String;
  begin
    result:=ASeries.Shapes.ByName[AName];

    if result=nil then
    begin
      tmp:=TGeo.FindSynonym(AName);

      if tmp<>'' then
         result:=ASeries.Shapes.ByName[tmp];
    end;
  end;

  function FindString(const S:String):TTeePolygon;
  begin
    if ByCode then
    begin
       result:=ASeries.Shapes.ByCode[S];
       {$IF DECLARED(TCountryGroupMap)}
       if (result=nil) and TWorldSeries.IsWorldMap(ASeries.Map) and
          (CountryAlpha2(S)<>'') then
          result:=ASeries.Shapes.ByCode[CountryAlpha2(S)];
       {$IFEND}
    end
    else
       result:=FindByName(S);
  end;

var
  Entity : TEntity;
  HasEntity : Boolean;

  function FindPolygon(const AShapes:TTeePolygonList; const AData:TDataItem; const AIndex:TInteger):TTeePolygon;
  var tmp : String;
      tmpIndex : TInteger;
  begin
    if HasEntity then
    begin
      if ByCode or (AData.Master=Entity.Name) then
         tmp:=Entity.CodeToString(AData,AIndex)
      else
      begin
        // Use THops ?
        case AData.Master.Kind of
          dkInt32: tmpIndex:=AData.Master.Int32Data.IndexOf(AData.Int32Data[AIndex]);
          dkInt64: tmpIndex:=AData.Master.Int64Data.IndexOf(AData.Int64Data[AIndex]);
           dkText: tmpIndex:=AData.Master.TextData.IndexOf(AData.TextData[AIndex]);
        else
          tmpIndex:=-1;
        end;

        if tmpIndex=-1 then
           tmp:=''
        else
           tmp:=Entity.CodeToString(Entity.Name,tmpIndex);
      end;
    end
    else
       tmp:=AData.DataToString(AIndex);

    if tmp='' then
       result:=nil
    else
       result:=FindString(tmp);
  end;

  procedure FillSingle(const AIndex:Integer);
  var tmpPoly : TTeePolygon;
  begin
    tmpPoly:=FindPolygon(ASeries.Shapes,AEntity,AIndex);

    if tmpPoly=nil then
    begin
      // Pending: Add an extra "Unknown" Series value?

      // Set all to Null?
      //raise EBIException.Create('Error Geo entity not found: '+AEntity.DataToString(t));
    end
    else
      SetPolyValue(tmpPoly,AIndex);
  end;

var
  tmpMultiData : TMasterDetail;

  function FindMaster(const AData:TDataItem; const S:String):TInteger;
  var t: TLoopInteger;
  begin
    for t:=0 to AData.Count-1 do
        if AData.DataToString(t)=S then
           Exit(t);

    result:=-1;
  end;

  function FindDetails(const S:String; out ACode:String):TNativeIntArray;
  var t,
      tmp  : Integer;
      tmpIndex : TNativeIntArray;
      tmpMaster : TDataItem;
  begin
    result:=nil;

    if ByCode then
       tmp:=FindMaster(tmpMultiData.Master.ID,S)
    else
       tmp:=FindMaster(tmpMultiData.Master.Name,S);

    if tmp=-1 then
       ACode:=''
    else
    begin
      if ByCode then
         ACode:=S
      else
         ACode:=tmpMultiData.Master.CodeToString(tmpMultiData.Master.ID,tmp);

      tmpMaster:=tmpMultiData.DetailToMaster;

      if TDataAccess(tmpMaster).IMaster.Index=nil then
         tmpMaster.CreateMasterIndex;

      tmpIndex:=TDataAccess(tmpMaster).IMaster.Index;

      for t:=0 to High(tmpIndex) do
          if tmpIndex[t]=tmp then
             result.Append(t);
    end;
  end;

  procedure FillMulti(const AIndex:Integer);

    function GetDetailShapes(const Detail:TNativeIntArray):TTeePolygons;
    var t,
        L : Integer;
        tmpS : String;
        tmp : TTeePolygon;
    begin
      L:=0;

      for t:=0 to High(Detail) do
      begin
        tmpS:=tmpMultiData.Detail.CodeToString(tmpMultiData.Detail.ID,Detail[t]);

        tmp:=ASeries.Shapes.ByCode[tmpS];

        if tmp<>nil then
        begin
          SetLength(result,L+1);
          result[L]:=tmp;
          Inc(L);
        end;
      end;
    end;

  var t : Integer;
      tmpCode,
      tmpS : String;
      tmpShapes : TTeePolygons;
  begin
    tmpS:=AEntity.DataToString(AIndex);

    tmpShapes:=GetDetailShapes(FindDetails(tmpS,tmpCode));

    {$IFDEF NEWWORLD}
    ASeries.Groups.Add(tmpS,tmpCode,tmpShapes);
    {$ENDIF}

    for t:=0 to High(tmpShapes) do
        SetPolyValue(tmpShapes[t],AIndex);
  end;

var t,
    tmpCount : Integer;
    tmp : TMasterDetail;
    tmpLink : TDataItem;
begin
  AEntity.Load;
  AData.Load;

  if IsMulti then
     TGeo.IsMultiEntity(AEntity,tmpMultiData);

  tmpLink:=TGeo.LinkedTo(AEntity);

  if tmpLink=nil then
     HasEntity:=False
  else
  begin
    HasEntity:=TMasterDetail.FindDetail(tmpLink.Parent,Entity);

    if not HasEntity then
    begin
      HasEntity:=TMasterDetail.FindMaster(tmpLink.Parent,tmp);

      if HasEntity then
         Entity:=tmp.Master;
    end;
  end;

  tmpCount:=AData.Count;

  if AEntity.Count<tmpCount then
     tmpCount:=AEntity.Count;

  if tmpCount>0 then
    for t:=0 to tmpCount-1 do
      if not AData.Missing[t] then
         if IsMulti then
            FillMulti(t)
         else
            FillSingle(t);
end;

procedure SetAllNull(const ASeries:TChartSeries);
var t : Integer;
begin
  ASeries.SetNull(0);

  {$IFNDEF FPC}
  // Speed trick
  for t:=1 to ASeries.Count-1 do
      TChartSeriesAccess(ASeries).FColors[t]:=clNone;
  {$ELSE}
      // Slower
      ASeries.SetNull(t);
  {$ENDIF}
end;

class function TGeoChart.CanReuse(const AChart: TBITChart;
                                  const AContext:TGeoContext): Boolean;
begin
  result:=(AChart.SeriesCount=1) and
          (AChart[0] is TWorldSeries) and
          (TWorldSeries(AChart[0]).Map=AContext.Map);
end;

class procedure TGeoChart.Fill(const AChart:TBITChart;
                               const AValues,AText:TDataItem;
                               const AContext:TGeoContext);

  function TrySplitLong(const S:String):String;
  var tmp,
      L : Integer;
  begin
    L:=Length(S);

    if L>40 then
    begin
      tmp:=L div 2;
      result:=Copy(S,1,tmp)+#13#10+Copy(S,tmp+1,Length(S));
    end
    else
       result:=S;
  end;

  function IsCountiesMap(const AMap:TWorldMap):Boolean;
  begin
    result:=(AMap=TWorldMap.wmUSACounties) or (AMap=TWorldMap.wmUSAAlaskaCounties);
  end;

  function FirstNonSubTable(const AData:TDataItem):TDataItem;
  begin
    result:=AData;

    while result.AsTable and
          (result.Items.Count=1) and
          result.Items[0].AsTable do
            result:=result.Items[0];
  end;

  procedure InitValues(var Values:TChartValues);
  var t : Integer;
  begin
    for t:=0 to High(Values) do
        Values[t]:=0;
  end;

  procedure SetDegreesFormat(const ASeries:TChartSeries);
  const DegreesFormat='#,##º';
  begin
    ASeries.GetHorizAxis.AxisValuesFormat:=DegreesFormat;
    ASeries.GetVertAxis.AxisValuesFormat:=DegreesFormat;
  end;

var tmpS : TWorldSeries;
    EntityItem : TDataItem;
begin
  TGeo.Check;

  // Optimization, call CreateMap constructor to pass Map
  // (this is much faster than normal Create and setting tmpS.Map:=...)
  if CanReuse(AChart,AContext) then
  begin
    tmpS:=TWorldSeries(AChart[0]);
    InitValues(tmpS.MandatoryValueList.Value);
    tmpS.MandatoryValueList.Modified:=True;
  end
  else
  begin
    tmpS:=TWorldSeries.CreateMap(AChart.Owner,AContext.Map);
    tmpS.ParentChart:=AChart;
  end;

  SetAllNull(tmpS);

  {$IFDEF NEWWORLD}
  tmpS.Groups.Clear;

  if AContext.IsMulti then
     tmpS.MapLegend.Style:=TMapLegendStyle.lsGroups
  else
  begin
    if IsCountiesMap(AContext.Map) then // <-- too many polygons
       tmpS.MapLegend.Style:=TMapLegendStyle.lsPalette // <-- show palette
    else
       tmpS.MapLegend.Style:=TMapLegendStyle.lsTexts;
  end;
  {$ENDIF}

  tmpS.Pen.Color:={$IFDEF FMX}TAlphaColors.Silver{$ELSE}clSilver{$ENDIF};

  AChart.ShowHideAxesWalls(False);

  EntityItem:=AContext.EntityItem;
  if EntityItem=nil then
     EntityItem:=AText;

  if (AValues<>nil) and (EntityItem<>nil) then
  begin
    FillPolygons(tmpS,FirstNonSubTable(AValues),EntityItem,AContext.ByCode,AContext.IsMulti);

    AChart.Legend.Title.Caption:=TrySplitLong(AValues.Name);
    AChart.Legend.TextStyle:=TLegendTextStyle.ltsLeftValue;

    if tmpS.Map=TWorldMap.wmWorld then
       tmpS.Entities.Antarctica.Visible:=False;
  end;

  // Degrees
  SetDegreesFormat(tmpS);
end;

function ContainsAlaskaHawaii(const Text:TDataItem; const ByCode:Boolean):Boolean;

  function TextContains(const AItems:Array of String):Boolean;
  var tmp : TTextMap;
      t : Integer;
      tmpExists : Boolean;
  begin
    tmp:=TGeo.TextMapOf(Text);

    for t:=Low(AItems) to High(AItems) do
        if tmp.Find(AItems[t],tmpExists)<>-1 then
           Exit(True);

    result:=False;
  end;

begin
  if ByCode then
     result:=TextContains(['AK','HI'])
  else
     result:=TextContains(['Alaska','Hawaii']);
end;

type
  TEntityMap=record
  public
    IsMulti,
    Synonyms : Boolean;
    Map : TWorldMap;
    Entity : TEntity;
  end;

  TEntityMaps=Array of TEntityMap;

  TEntityMapsHelper=record helper for TEntityMaps
  private
    class procedure Check; static;
    function FindMapIn(const AData:TDataItem; out AContext:TGeoContext):Boolean;
  public
    procedure Add(const AMap:TWorldMap;
                  const AEntity:TEntity;
                  const UseSynonyms:Boolean=False);

    procedure AddMulti(const AMap:TWorldMap;
                       const AEntity:TEntity;
                       const UseSynonyms:Boolean=False);

    function Count:Integer; inline;
  end;

var
  IEntityMaps:TEntityMaps=nil;

function TEntityMapsHelper.Count:Integer;
begin
  result:=Length(Self);
end;

class procedure TEntityMapsHelper.Check;
{$IF DECLARED(TRegionalMap)}
var m : TRegionalMap;
    {$IF DECLARED(TDetailMap)}
    d : TDetailMap;
    {$IFEND}
    RegionalEntity : TEntity;
{$IFEND}
begin
  if IEntityMaps=nil then
  begin
    TGeo.Check;

    IEntityMaps.Add(TWorldMap.wmWorld,TGeo.Entities.Country,True);

    IEntityMaps.AddMulti(TWorldMap.wmWorld,TGeo.Continents);

    {$IFDEF NEWWORLD}
    IEntityMaps.Add(TWorldMap.wmAustraliaStates,TGeo.Entities.Australia.Lands);
    IEntityMaps.Add(TWorldMap.wmAustraliaCounties,TGeo.Entities.Australia.Counties);
    {$ENDIF}

    IEntityMaps.Add(TWorldMap.wmChina,TGeo.Entities.China.Provinces);

    {$IFDEF NEWWORLD}
    IEntityMaps.Add(TWorldMap.wmChinaProvinces,TGeo.Entities.China.Prefectures);
    {$ENDIF}

    {$IF NOT DECLARED(wmFranceRegions)}
    IEntityMaps.AddMulti(TWorldMap.wmFrance,TGeo.Entities.France.Regions);
    {$IFEND}
    IEntityMaps.Add(TWorldMap.wmFrance,TGeo.Entities.France.Departements);

    {$IF NOT DECLARED(wmIndiaStates)}
    IEntityMaps.AddMulti(TWorldMap.wmGermany,TGeo.Entities.Germany.States);
    {$IFEND}
    IEntityMaps.Add(TWorldMap.wmGermany,TGeo.Entities.Germany.Districts);

    {$IF NOT DECLARED(wmIndiaStates)}
    IEntityMaps.AddMulti(TWorldMap.wmJapan,TGeo.Entities.Japan.Regions);
    {$IFEND}
    IEntityMaps.Add(TWorldMap.wmJapan,TGeo.Entities.Japan.Prefectures);

    {$IF NOT DECLARED(wmIndiaStates)}
    IEntityMaps.AddMulti(TWorldMap.wmSpain,TGeo.Entities.Spain.Regions);
    {$IFEND}
    IEntityMaps.Add(TWorldMap.wmSpain,TGeo.Entities.Spain.Provinces);

    {$IF NOT DECLARED(wmUKNUTS)}
    IEntityMaps.AddMulti(TWorldMap.wmUK,TGeo.Entities.UK.NUTS);
    {$IFEND}
    IEntityMaps.Add(TWorldMap.wmUK,TGeo.Entities.UK.Counties);

    IEntityMaps.Add(TWorldMap.wmUSA,TGeo.Entities.USA.States);
    IEntityMaps.Add(TWorldMap.wmUSACounties,TGeo.Entities.USA.Counties);

    {$IF DECLARED(TRegionalMap)}
    {$IF DECLARED(wmCataloniaComarques)}
    if TGeo.TryEntity('Catalonia','Municipis',RegionalEntity) then
       IEntityMaps.Add(TWorldMap.wmCatalonia,RegionalEntity);
    {$IFEND}

    for m:=Low(TRegionalMap) to High(TRegionalMap) do
        if TGeo.TryEntity(RegionalMaps[m].Country,RegionalMaps[m].Level,RegionalEntity) then
           IEntityMaps.Add(m,RegionalEntity);

    {$IF DECLARED(TDetailMap)}
    for d:=Low(TDetailMap) to High(TDetailMap) do
        if TGeo.TryEntity(DetailMaps[d].Country,DetailMaps[d].Level,RegionalEntity) then
           IEntityMaps.Add(d,RegionalEntity);
    {$IFEND}
    {$IFEND}
  end;
end;

function FindMapEntities(const Text:TDataItem; out AContext:TGeoContext):Boolean;
var t : Integer;
begin
  for t:=0 to High(IEntityMaps) do
      if TGeo.AllFoundIn(Text,IEntityMaps[t].Entity,IEntityMaps[t].Synonyms,AContext.ByCode) then
      begin
        AContext.Map:=IEntityMaps[t].Map;

        if AContext.Map=TWorldMap.wmUSA then
        begin
          if ContainsAlaskaHawaii(Text,AContext.ByCode) then
             AContext.Map:=TWorldMap.wmUSAHawaiiAlaska;
        end
        else
        if AContext.Map=TWorldMap.wmUSACounties then
        begin
          if ContainsAlaskaHawaii(Text,AContext.ByCode) then
             AContext.Map:=TWorldMap.wmUSAAlaskaCounties;
        end;

        Exit(True);
      end;

  result:=False;
end;

class function TGeoChart.AreEntities(const Text:TDataItem; out AContext:TGeoContext):Boolean;

  function IsNumeric(const Text:TDataItem):Boolean;
  var t : Integer;
      tmp : Int64;
  begin
    Text.Load;

    for t:=0 to Text.Count-1 do
        if TryStrToInt64(Text.TextData[t],tmp) then
           Exit(True);

    result:=False;
  end;

  function FindBestWorldMap:TWorldMap;
  begin
    // Pending: Try to reduce to the smaller map that includes all Text.TextData countries
    result:=TWorldMap.wmWorld;
  end;

begin
  {$IF DECLARED(TCountryGroupMap)}
  if (Text.Kind=TDataKind.dkText) and (Text.Count>=3) then
  begin
    Text.Load;
    if TryCountryGroup(Text.TextData,AContext.Map) then
    begin
      AContext.ByCode:=True;
      Exit(True);
    end;
  end;
  {$IFEND}

  if (Text.Kind=TDataKind.dkText) and (Text.Count>0) and (not IsNumeric(Text)) then
  begin
    AContext.ByCode:=False;

    result:=FindMapEntities(Text,AContext);

    if result then
       if AContext.Map=TWorldMap.wmWorld then
          AContext.Map:=FindBestWorldMap;
  end
  else
    result:=False;
end;

class function TGeoChart.Guess(const X,Text:TDataItem;
                               out AContext:TGeoContext):Boolean;

  function LinkedToGeo(const AData:TDataItem):Boolean;
  var tmp : TDataItem;
  begin
    tmp:=TGeo.LinkedTo(AData);
    result:=(tmp<>nil) and IEntityMaps.FindMapIn(tmp,AContext);

    if result then
    begin
      AContext.EntityItem:=AData;

      {$IF DECLARED(TRegionalMap)}
      // Geo rows have unique IDs even when districts share a name.
      {$IF DECLARED(TDetailMap)}
      if (AData=tmp) and (AContext.Map in RegionalMapSet) then
      {$ELSE}
      if (AData=tmp) and (AContext.Map in [Low(TRegionalMap)..High(TRegionalMap)]) then
      {$IFEND}
      begin
        AContext.EntityItem:=tmp.Parent['ID'];
        AContext.ByCode:=True;
      end;
      {$IFEND}
    end;
  end;

begin
  TGeo.Check;

  AContext:=Default(TGeoContext);
  if LinkedToGeo(Text) or LinkedToGeo(X) then
     Exit(True);

  result:=(Text<>nil) and AreEntities(Text,AContext);
  if result then
     AContext.EntityItem:=Text;
end;

{ TEntityMapsHelper }

procedure TEntityMapsHelper.Add(const AMap: TWorldMap;
                                const AEntity:TEntity;
                                const UseSynonyms: Boolean);
var L : Integer;
begin
  L:=Length(Self);
  SetLength(Self,L+1);

  Self[L].Synonyms:=UseSynonyms;
  Self[L].Map:=AMap;
  Self[L].Entity:=AEntity;
end;

procedure TEntityMapsHelper.AddMulti(const AMap:TWorldMap;
                                     const AEntity:TEntity;
                                     const UseSynonyms:Boolean=False);
begin
  Add(AMap,AEntity,UseSynonyms);
  Self[Count-1].IsMulti:=True;
end;

function TEntityMapsHelper.FindMapIn(const AData: TDataItem;
  out AContext: TGeoContext):Boolean;
var t : Integer;
begin
  Check;

  AContext.ByCode:=False;
  AContext.Map:=TWorldMap.wmWorld;

  for t:=0 to High(Self) do
      if Self[t].Entity.Data=AData.Parent then
      begin
        AContext.Map:=Self[t].Map;
        AContext.ByCode:=AData=Self[t].Entity.ID;
        AContext.IsMulti:=Self[t].IsMulti;

        Exit(True);
      end;

  result:=False;
end;

{$IF DECLARED(TDetailMap)}
initialization
  BackgroundMaps:=MapCatalog;
{$IFEND}
end.
