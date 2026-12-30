{*********************************************}
{  TeeBI Software Library                     }
{  TChart output                              }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit VCLBI.Chart;
{.$DEFINE FMX}

{$SCOPEDENUMS ON}

interface

uses
  System.Classes, System.SysUtils, System.Generics.Collections, Data.DB,

  {$IFDEF FMX}
  FMX.Controls,
  FMXTee.Constants, FMXTee.Procs, FMXBI.DataControl, FMXBI.Grid,
  {$ELSE}
  Winapi.Messages,
  VCLTee.TeeConst, VCLTee.TeeProcs, VCLBI.DataControl, VCLBI.Grid,
  VCLTee.TeeGDIPlus,
  {$ENDIF}

  {$IFDEF FPC}
  {$DEFINE TEEPRO} // <-- TeeChart Lite or Pro ?
  {$ELSE}

  {$IF TeeMsg_TeeChartPalette='TeeChart'}
  {$DEFINE TEEPRO} // <-- TeeChart Lite or Pro ?
  {$ENDIF}
  {$ENDIF}

  {$IFDEF FMX}
  System.UITypes, FMXTee.Chart, FMXTee.Engine, FMXTee.Series,
  FMXBI.Chart.Plugin,

  {$IFDEF TEEPRO}
  FMXBI.Chart.Geo,
  {$ENDIF}

  {$ELSE}

  VCL.Graphics, VCL.Controls, VCLTee.Chart, VCLTee.TeEngine, VCLTee.Series,
  VCLBI.Chart.Plugin,

  {$IFDEF TEEPRO}
  VCLBI.Chart.Geo,
  {$ENDIF}

  {$ENDIF}

  BI.DataItem, BI.Arrays, BI.Summary, BI.DataSource, BI.Info;

type
  TBIChartItems=class(TPersistent)
  private
    IX,
    IZ,
    IText,
    IGroup,
    IColors : String;

    IY : TTextArray;

    {$IFDEF TEEPRO}
    FGeoContext : TGeoContext;
    {$ENDIF}

    procedure ExchangeXY;
    procedure ExchangeXZ;
    procedure ExchangeYZ;
    procedure Guess(const Fields:TDataArray);
    procedure GetXYZ(out AX,AY,AZ:TDataItem);
    procedure MoveXToY;

    procedure ReadColors(Reader: TReader);
    procedure ReadGroup(Reader: TReader);
    procedure ReadText(Reader: TReader);
    procedure ReadX(Reader: TReader);
    procedure ReadY(Reader: TReader);
    procedure ReadZ(Reader: TReader);
    procedure WriteColors(Writer: TWriter);
    procedure WriteGroup(Writer: TWriter);
    procedure WriteText(Writer: TWriter);
    procedure WriteX(Writer: TWriter);
    procedure WriteY(Writer: TWriter);
    procedure WriteZ(Writer: TWriter);
  protected
    procedure DefineProperties(Filer: TFiler); override;
    procedure Loaded(const AData:TDataArray);
  public
    X,
    Z,
    Text,
    Colors,
    Group : TDataItem;

    Y : TDataArray;

    procedure Clear;

    function CanFinancial:Boolean;
    function CanGeoGraphic:Boolean;
    function CanThreeD:Boolean;
    function CanXYZ:Boolean;
  end;

  {$IFNDEF FPC}
  TGetText=TFunc<Integer,String>;
  {$ENDIF}

  TBIChartMode=(Automatic, XY, ThreeD, Financial, Geographic);
  TBIChart3DMode=(Automatic, Table, Grid, XYZ);
  TBIChartDimensions=(Automatic, View2D, Orthogonal, View3D);
  TBIChartLegend=(Automatic, Show, Hide);
  TBIChartOthers=(Automatic, Yes, No);
  TBIChartMarks=(Automatic, Show, Hide);
  TBIChartTitle=(Automatic, Custom);
  TBISeriesDirection=(Automatic, Horizontal, Vertical);

  TBIChart=class;

  TBIChartOptions=class(TPersistent)
  private
    FDimensions: TBIChartDimensions;
    FDirection : TBIChartDirection;
    FItems : TBIChartItems;
    FLegend: TBIChartLegend;
    FMarks: TBIChartMarks;
    FOthers: TBIChartOthers;
    FMode: TBIChartMode;
    FSeriesDirection: TBISeriesDirection;
    FStacked: TBIChartStacked;
    FTitle: TBIChartTitle;
    FXYZMode: TBIChart3DMode;

    IChart : TBIChart;

    ISeries2D,
    ISeries3D : TChartSeriesClass;

    procedure Finish;
    procedure FinishViewDimensions;
    function GetSeries2D: TChartSeriesClass;
    function GetSeries3D: TChartSeriesClass;

    procedure InitAllMarksVisible;
    procedure InitChartDimensions;
    procedure InitChartLegend;
    procedure InitChartMarks;
    procedure InitChartTitle(Value:String='');
    procedure InitSeries2D;
    procedure InitSeries3D;

    function Loading:Boolean;

    procedure Loaded;

    procedure SetDimensions(const Value: TBIChartDimensions);
    procedure SetDirection(const Value: TBIChartDirection);
    procedure SetItems(const Value: TBIChartItems);
    procedure SetLegend(const Value: TBIChartLegend);
    procedure SetMarks(const Value: TBIChartMarks);
    procedure SetOthers(const Value:TBIChartOthers);
    procedure SetMode(const Value: TBIChartMode);
    procedure SetSeries2D(const Value: TChartSeriesClass);
    procedure SetSeries3D(const Value: TChartSeriesClass);
    procedure SetSeriesDirection(const Value: TBISeriesDirection);
    procedure SetStacked(const Value: TBIChartStacked);
    procedure SetTitle(const Value: TBIChartTitle);
    procedure SetXYZMode(const Value: TBIChart3DMode);
  public
    Constructor Create(const AChart:TBIChart);
    Destructor Destroy; override;

    procedure Assign(Source:TPersistent); override;

    procedure ChangeSeries2D(const AClass:TChartSeriesClass;
                             const AHorizontal,ALinePointer:Boolean);

    procedure ApplyAutoLegend;
    procedure ApplyAutoColors(const Axis:TDataItem=nil);

    property Series2D:TChartSeriesClass read GetSeries2D write SetSeries2D;
    property Series3D:TChartSeriesClass read GetSeries3D write SetSeries3D;
  published
    property Dimensions:TBIChartDimensions read FDimensions write SetDimensions
                        default TBIChartDimensions.Automatic;

    property Direction:TBIChartDirection read FDirection write SetDirection default TBIChartDirection.Automatic;
    property Items:TBIChartItems read FItems write SetItems;
    property Legend:TBIChartLegend read FLegend write SetLegend
                        default TBIChartLegend.Automatic;
    property Marks:TBIChartMarks read FMarks write SetMarks
                        default TBIChartMarks.Automatic;
    property Others:TBIChartOthers read FOthers write SetOthers default TBIChartOthers.Automatic;
    property Mode:TBIChartMode read FMode write SetMode default TBIChartMode.Automatic;
    property SeriesDirection: TBISeriesDirection read FSeriesDirection write SetSeriesDirection
                          default TBISeriesDirection.Automatic;
    property Stacked:TBIChartStacked read FStacked write SetStacked
                        default TBIChartStacked.Automatic;
    property Title:TBIChartTitle read FTitle write SetTitle
                        default TBIChartTitle.Automatic;
    property XYZMode:TBIChart3DMode read FXYZMode write SetXYZMode default TBIChart3DMode.Automatic;
  end;

  {$IF Defined(CompilerVersion)}
   {$IF CompilerVersion>=23}
  [ComponentPlatformsAttribute(TeeAllComponentPlatformIDs)]
   {$ENDIF}
  {$ENDIF}
  TBIChart=class(TBIDataControl)
  private
    FOptions : TBIChartOptions;

    IDataInfo : TDataInfo;
    FOtherRows : TArray<Integer>;
    FVisibleRows : TArray<Integer>;
    IPercentComposition : Boolean;
    IDirtyData : TDataItem;
    FTrackRows : Boolean;
    FPointRows : TObjectDictionary<TChartSeries,TList<TInteger>>;
    procedure SetTrackRows(const Value:Boolean);
    {$IFDEF TEEPRO}
    function TryGeometry(const Data:TDataArray):Boolean;
    {$ENDIF}
    function StartRows(const Series:TChartSeries):TList<TInteger>;

    function TryOthers(const Items:TBIChartItems):Boolean;
    procedure AddXY(const AItems:TBIChartItems);

    procedure ApplyData(const AData:TDataItem);
    procedure CreateChart;
    function CreateSeries(const X,Y:TDataItem; const AClass:TChartSeriesClass=nil):TChartSeries;
    function DirectChart:TBITChart;
    procedure FillSeries(const ASeries:TChartSeries; const X,Y,AText:TDataItem);
    function DoFreeSeries:Boolean;
    function GetChart:TBITChart;
    function GuessRealData(const AData:TDataArray):TDataArray;
    function IsDesigning:Boolean;
    procedure SetOptions(const Value: TBIChartOptions);
  protected
    Index : TCursorIndex;

    RealDirection : TBIChartDirection;
    RealMode : TBIChartMode;
    RealMode3D : TBIChart3DMode;

    procedure ExchangeXY;
    procedure ExchangeYZ;
    procedure ExchangeXZ;

    procedure Notification(AComponent:TComponent; Operation:TOperation); override;
    procedure AddItemsCount(const AMain:TDataItem); virtual;
    procedure DirectRefresh;
    procedure Loaded; override;

    {$IFDEF FMX}
    procedure Paint; override;
    {$ELSE}
    procedure WMPaint(var Message: TWMPaint); message WM_PAINT;
    {$ENDIF}

    procedure ReadState(Reader: TReader); override;
    procedure ResetTheme;
    procedure SetDataDirect(const Value: TDataItem); override;
  public
    Constructor Create(AOwner:TComponent); override;
    Destructor Destroy; override;

    procedure Assign(Source:TPersistent); override;

    {$IFDEF TEEPRO}
    procedure FillGridXYZ(const X,Y,Z:TDataItem; const SeriesClass:TChartSeriesClass);
    {$ENDIF}
    procedure FillBySeries(const Axis,Split,Measure:TDataItem);
    function PointToRow(const ASeries:TChartSeries; const AValueIndex:Integer;
                        out ARow:TInteger):Boolean;
    // Original zero-based row indices for a grouped chart, empty otherwise.
    property OtherRows:TArray<Integer> read FOtherRows;
    property VisibleRows:TArray<Integer> read FVisibleRows;

    procedure CheckPendingData;
    procedure Clear;

    {$IFNDEF FPC}
    procedure Fill(const Map:TDataMap; const Text:TGetText=nil); overload;
    {$ENDIF}

    procedure Fill(const AData:TDataArray); overload;
    procedure Fill(const AItems:TDataItems); overload;
    procedure Fill(const AHistogram:THistogram; const ASource:TDataItem); overload;
    procedure Fill(const ASummary:TSummary); overload;
    procedure Fill(const ACursor:TDataCursor; const AItems:TDataArray=nil); overload;

    function GetChildOwner: TComponent; override;
    Procedure GetChildren(Proc:TGetChildProc; Root:TComponent); override;

    procedure ApplyAutoAxes;
    procedure SetTwoAxes;
    procedure SplitAxes(const Vertical:Boolean);
  published
    // Enable before filling. Refill after manually changing the series order.
    property TrackRows:Boolean read FTrackRows write SetTrackRows default False;
    property Chart:TBITChart read GetChart;

    {$IFNDEF FMX}
    property Height default 250;
    property Width default 400;
    {$ENDIF}

    property Options:TBIChartOptions read FOptions write SetOptions;
  end;

implementation

uses
  BI.Analyzer,
  {$IFDEF FMX}
  FMXTee.Canvas, FMXTee.Store,

  {$IFDEF TEEPRO}
  FMXTee.Series.Map, FMXTee.Import.GeoJSON,
  FMXBI.Chart.Financial, FMXBI.Chart.ThreeD,
  {$ENDIF}

  {$ELSE}
  VCLTee.TeCanvas, VCLTee.TeeStore,

  {$IFDEF TEEPRO}
  VCLTee.TeeMapSeries, VCLTee.TeeGeoJSON,
  VCLBI.Chart.Financial, VCLBI.Chart.ThreeD,
  {$ENDIF}

  {$ENDIF}

  System.Math, System.Generics.Defaults,
  BI.Persist, BI.Store.Component, BI.Geographic, BI.Expression;

function MapCount(const AData:TDataItem):TInteger;
begin
  if AData=nil then
     result:=0
  else
  begin
    AData.Load;
    AData.Stats;

    if AData.DataMap=nil then
       result:=0
    else
       result:=AData.DataMap.Count;
  end;
end;

type
  TDataItemAccess=class(TDataItem);
  TBITChartAccess=class(TBITChart);

function IsDatePart(const AData:TDataItem):Boolean;
begin
  result:=TDataItemAccess(AData).IDate<>TDateTimePart.None;
end;

function CanBeMeasure(const ANumeric:TDataItem):Boolean;
begin
  result:=(ANumeric.Kind<>dkDateTime) and (not ANumeric.Primary) and
         //(not TDataItemAccess(ANumeric).HasMaster) and
         (not IsDatePart(ANumeric)) and
         (not ANumeric.Missing.All);

//  if result then
//     result:=(ANumeric.Count=1) or (MapCount(ANumeric)>1);
end;

function IsNumericOrDateTime(const AData:TDataItem):Boolean;
begin
  if AData=nil then
     result:=False
  else
  if AData.AsTable and (AData.Items.Count>0) then
     result:=IsNumericOrDateTime(AData.Items[0])
  else
     result:=AData.Kind.IsNumeric or (AData.Kind=TDataKind.dkDateTime);
end;

function IsMeasure(const AData:TDataItem):Boolean;
begin
  result:=IsNumericOrDateTime(AData) and (AData.AsTable or CanBeMeasure(AData));
end;

function LastUniqueTable(const AData:TDataItem):TDataItem;
begin
  result:=AData;

  while (result.Items.Count=1) and result.Items[0].AsTable do
        result:=result.Items[0];
end;

function HasMeasures(const AData:TDataItem):Boolean;
begin
  result:=IsMeasure(LastUniqueTable(AData));
end;

{ TBIChartItems }

procedure TBIChartItems.GetXYZ(out AX, AY, AZ: TDataItem);
var Offset : Integer;
begin
  AX:=X;
  AZ:=Z;
  AY:=nil;
  Offset:=0;

  if (AX=nil) and (Y.Count>0) then
  begin
    AX:=Y[0];
    Inc(Offset);
  end;

  if Y.Count>Offset then
     AY:=Y[Offset];

  if (AZ=nil) and (Y.Count>Offset+1) then
     AZ:=Y[Offset+1];
end;

{$I ..\BI.Chart.Fields.inc}

procedure TBIChartItems.Guess(const Fields:TDataArray);
var AData:TDataArray;

  function AnyOfKind(const AData:TDataArray; const AKind:TDataKind):TDataItem;
  var tmp : TDataItem;
  begin
    for tmp in AData do
        if tmp.AsTable then
        begin
          result:=AnyOfKind(tmp.Items.AsArray,AKind);

          if result<>nil then
             Exit;
        end
        else
        if tmp.Kind=AKind then
           Exit(tmp);

    result:=nil;
  end;

  procedure SwapItems(var A,B:TDataItem);
  var tmp : TDataItem;
  begin
    tmp:=A;
    A:=B;
    B:=tmp;
  end;

  procedure GetXY(out X,Y:TDataItem);

    function ExistsBetterY(const AFrom:Integer):Boolean;
    var t : Integer;
        tmp : TDataItem;
    begin
      for t:=AFrom to High(AData) do
      begin
        tmp:=AData[t];

        if IsMeasure(tmp) then
           if tmp.AsTable or (MapCount(tmp)>MapCount(Y)) then
              Exit(True);
      end;

      result:=False;
    end;

  var t : Integer;
      tmp : TDataItem;
      tmpLinked : TDataItem;
  begin
    X:=nil;
    Y:=nil;

    for t:=0 to High(AData) do
    begin
      tmp:=AData[t];

      tmpLinked:=TGeo.LinkedTo(tmp);

      if tmpLinked<>nil then
      begin
        X:=tmp;
      end
      else
      if IsNumericOrDateTime(tmp) and (tmp.Kind<>dkDateTime) and (not IsDatePart(tmp)) then
      begin
        if (Y=nil) and CanBeMeasure(tmp) then
           Y:=tmp
        else
        if X=nil then
        begin
          if MapCount(tmp)>1 then
          begin
            if (Y<>nil) and TDataItemAccess(Y).HasMaster then
            begin
              X:=Y;
              Y:=tmp;
            end
            {
            // Do not set X here, (too early)
            else
               X:=tmp};
          end;
        end;

        if (X<>nil) and (Y<>nil) then
        begin
          if X.AsTable and (not Y.AsTable) then
             SwapItems(X,Y)
          else
          begin
            X.Stats;

            if (X.DataMap<>nil) and (X.DataMap.Sorted=TDataOrder.None) then
            begin
              Y.Stats;

              if (Y.DataMap<>nil) and (Y.DataMap.Sorted<>TDataOrder.None) then
                 SwapItems(X,Y);
            end;
          end;

          if ExistsBetterY(t+1) then
             Y:=nil
          else
             break; // Z ??
        end;
      end;
    end;

    (* Breaks Geo guess !
    // Hardcoded minimum of 10 points to use XY
    if X<>nil then
       if X.Count<10 then
          X:=nil;
    *)
  end;

  function TryGetAnyNot(const Y:TDataArray; const ForLabels:Boolean=False):TDataItem;
  var tmp : TDataItem;
  begin
    for tmp in AData do
        if tmp.Kind<>TDataKind.dkUnknown then
           if not Y.Exists(tmp) then
              if (tmp.Count>1) and ((not ForLabels) or (Length(AData)<3) or (not IsMeasure(tmp))) then
                 Exit(tmp);

    result:=nil;
  end;

  procedure TryAddOtherY;
  var tmp : TDataItem;
  begin
    for tmp in AData do
      if (tmp<>X) and (tmp<>Text) then
         if not Y.Exists(tmp) then
            if HasMeasures(tmp) then
            begin
              if tmp.AsTable then
                 if (Text=nil) and (Y.Count=1) then
                 begin
                   Text:=Y[0];
                   Y:=nil;
                 end;

              Y.Add(tmp);
            end;
  end;

  procedure TryFindX;
  var tmp : TDataItem;
  begin
    if Y.Count=2 then
    begin
      if SameText(Y[0].Name,'X') and
         SameText(Y[1].Name,'Y') then
      begin
        X:=Y[0];
        Y.Delete(0);
      end
      else
      if SameText(Y[1].Name,'X') and
         SameText(Y[0].Name,'Y') then
      begin
        X:=Y[1];
        Y.Delete(1);
      end;
    end
    else
    if Y.Count=1 then
    begin
      tmp:=TryGetAnyNot(Y);

      if tmp<>nil then
      begin
        if SameText(Y[0].Name,'X') and
           SameText(tmp.Name,'Y') then
        begin
          X:=Y[0];
          Y[0]:=tmp;
        end
        else
        if SameText(Y[0].Name,'Y') and
           SameText(tmp.Name,'X') then
             X:=tmp;
      end;
    end;
  end;

  function FirstDatePart:TDataItem;
  var Item : TDataItem;
  begin
    for Item in AData do
        if IsDatePart(Item) then
           Exit(Item);

    result:=nil;
  end;

  {$IFDEF TEEPRO}
  function GuessXYZ:Boolean;
  var AX,AY,AZ : TDataItem;
  begin
    result:=False;
    if Length(AData)<>3 then
       Exit;

    AX:=AData.Find('X');
    AY:=AData.Find('Y');
    AZ:=AData.Find('Z');
    if (AX=nil) or (AY=nil) or (AZ=nil) or AX.AsTable or AY.AsTable or AZ.AsTable or
       (AX.Parent=nil) or (AX.Parent<>AY.Parent) or (AX.Parent<>AZ.Parent) or
       (not AX.Kind.IsNumeric) or (not AY.Kind.IsNumeric) or (not AZ.Kind.IsNumeric) then
       Exit;

    X:=AX;
    Y.Add(AY);
    Z:=AZ;
    result:=True;
  end;

  {$ENDIF}

var tmpY : TDataItem;
begin
  AData:=ChartRowFields(Fields);
  {$IFDEF TEEPRO}
  if GuessXYZ then
     Exit;
  {$ENDIF}

  GetXY(X,tmpY);

  if tmpY<>nil then
     Y.Add(tmpY);

  if X=nil then
     TryFindX;

  if (X=nil) and (Y<>nil) then
     X:=AnyOfKind(AData,dkDateTime);

  Text:=AnyOfKind(AData,dkText);

  if (Text=nil) and (X=nil) then
     Text:=FirstDatePart;

  if (Text=nil) and (X=nil) then
     Text:=TryGetAnyNot(Y,True);

  if Text=nil then
     Text:=AnyOfKind(AData,dkBoolean);

  TryAddOtherY;

  if X<>nil then
     if Y.Count>1 then
        Z:=Y[1];
end;

procedure TBIChartItems.Loaded(const AData:TDataArray);

  // Naive search
  function FindData(const AName:String):TDataItem;
  var t : Integer;
  begin
    if AName<>'' then
       for t:=0 to AData.Count-1 do
           if SameText(AData[t].Name,AName) then
              Exit(AData[t]);

    result:=nil;
  end;

  procedure TryAddY(const AData:TDataItem);
  var L : Integer;
  begin
    if AData=nil then
       // raise !
    else
    begin
      L:=Length(Y);
      SetLength(Y,L+1);
      Y[L]:=AData;
    end;
  end;

var t,
    L : Integer;
begin
  X:=FindData(IX);
  Z:=FindData(IZ);
  Text:=FindData(IText);
  Group:=FindData(IGroup);
  Colors:=FindData(IColors);

  if IY<>nil then
  begin
    Y:=nil;

    L:=Length(IY);

    for t:=0 to L-1 do
        TryAddY(FindData(IY[t]));
  end;
end;

// Move back X to Y
procedure TBIChartItems.MoveXToY;
begin
  if X<>nil then
  begin
    Y.Insert(X,1);
    X:=nil;
  end;
end;

{ TBIChart }

function TBIChart.DoFreeSeries:Boolean;
begin
  case RealMode of
    TBIChartMode.XY: result:=True;

  {$IFDEF TEEPRO}
       TBIChartMode.ThreeD: result:=not TThreeDChart.CanReuse(Chart);
    TBIChartMode.Financial: result:=not TFinancialChart.CanReuse(Chart);
   TBIChartMode.Geographic: result:=not TGeoChart.CanReuse(Chart,Options.Items.FGeoContext);
  {$ENDIF}
  else
    result:=True;
  end;
end;

procedure TBIChart.SetTrackRows(const Value:Boolean);
begin
  FTrackRows:=Value;
  if not Value then
     FreeAndNil(FPointRows);
end;

procedure TBIChart.Notification(AComponent:TComponent; Operation:TOperation);
begin
  if (Operation=opRemove) and (FPointRows<>nil) and (AComponent is TChartSeries) then
     FPointRows.Remove(TChartSeries(AComponent));
  inherited;
end;

function TBIChart.StartRows(const Series:TChartSeries):TList<TInteger>;
begin
  if not FTrackRows then
     Exit(nil);

  if FPointRows=nil then
     FPointRows:=TObjectDictionary<TChartSeries,TList<TInteger>>.Create([doOwnsValues]);
  result:=TList<TInteger>.Create;
  FPointRows.AddOrSetValue(Series,result);
  Series.FreeNotification(Self);
end;

function TBIChart.PointToRow(const ASeries:TChartSeries; const AValueIndex:Integer;
                             out ARow:TInteger):Boolean;
var Rows:TList<TInteger>;
begin
  ARow:=-1;
  if (FPointRows<>nil) and (ASeries<>nil) and (AValueIndex>=0) and
     FPointRows.TryGetValue(ASeries,Rows) and (Rows.Count=ASeries.Count) and
     (AValueIndex<Rows.Count) then
     ARow:=Rows[AValueIndex];
  result:=ARow>=0;
end;

{$I ..\BI.Chart.Series.inc}

procedure TBIChart.Clear;
begin
  if FPointRows<>nil then FPointRows.Clear;
  FOtherRows:=nil;
  FVisibleRows:=nil;
  IPercentComposition:=False;
  RealDirection:=TBIChartDirection.Automatic;
  Chart.Init(DoFreeSeries);

  Chart.Legend.Visible:=Options.Legend<>TBIChartLegend.Hide;
end;

Constructor TBIChart.Create(AOwner: TComponent);
begin
  inherited;

  FOptions:=TBIChartOptions.Create(Self);

  Height:=250;
  Width:=400;

  {$IFNDEF FMX}
  {$IFNDEF FPC}
  BevelOuter:=bvNone;
  {$ENDIF}
  {$ENDIF}

  if IsDesigning then
  begin
    {$IFNDEF FPC}
    Padding.Top:=24; // <-- temporary workaround to enable mouse drag of TBIChart at design-time
    {$ENDIF}

    if (not Assigned(Owner)) or (not (csLoading in Owner.ComponentState)) then
       CreateChart;
  end;
end;

Destructor TBIChart.Destroy;
begin
  FreeAndNil(FPointRows);
  IDataInfo.Free;
  FOptions.Free;
  inherited;
end;

function TBIChart.IsDesigning:Boolean;
begin
  result:=csDesigning in ComponentState;
end;

const
  LightSilver={$IFDEF FMX}$FFE6E6E6{$ELSE}$E6E6E6{$ENDIF};

procedure TBIChart.ResetTheme;
var t : Integer;
begin
  Chart.Walls.Hide;

  Chart.Legend.Transparent:=True;

  for t:=0 to Chart.Axes.Count-1 do
      Chart.Axes[t].Grid.Color:=LightSilver;
end;

{ Not a good solution to avoid design-time dragging of Chart inside BIChart
type
  TComponentAccess=class(TComponent);

procedure TBIChart.FixDesigntime(const AComponent:TComponent);
begin
  TComponentAccess(AComponent).SetDesigning(False);
end;
}

procedure TBIChart.CreateChart;
var tmp : TBITChart;
begin
  tmp:=TBITChart.Create(Owner);
  tmp.Parent:=Self;

  TBITChart.TrySetName(tmp,'BITChart');

  tmp.Init(True);
end;

function TBIChart.GetChildOwner: TComponent;
begin
  result:=Owner;
end;

function TBIChart.DirectChart:TBITChart;
var tmp : TControl;
begin
  tmp:=ControlOfClass(TBITChart);

  if tmp=nil then
     result:=nil
  else
     result:=tmp as TBITChart;
end;

Procedure TBIChart.GetChildren(Proc:TGetChildProc; Root:TComponent);
begin
  inherited;

  if DirectChart<>nil then
     if (Root=Self) and ((DirectChart.Owner<>Root) or (DirectChart.Owner=nil)) then
        Proc(DirectChart);
end;

procedure TBIChart.ApplyData(const AData:TDataItem);
var tmp : TDataArray;
begin
  if AData=nil then
     Options.FItems.Clear
  else
  begin
    AData.Load;

    SetLength(tmp,1);
    tmp[0]:=AData;
    Fill(tmp);

    Options.InitChartTitle(AData.Name);
  end;
end;

procedure TBIChart.Assign(Source: TPersistent);
begin
  if Source is TBIChart then
     Options.Assign(TBIChart(Source).Options);

  inherited;
end;

procedure TBIChart.CheckPendingData;
var tmp : String;
begin
  if IDirtyData<>nil then
  begin
    if Options.Title=TBIChartTitle.Automatic then
       tmp:=''
    else
       tmp:=Chart.Title.Caption;

    Chart.Init(DoFreeSeries);

    Chart.Title.Caption:=tmp;

    if not (csLoading in ComponentState) then
       ApplyData(IDirtyData);

    IDirtyData:=nil;
  end;
end;

{$IFDEF FMX}
procedure TBIChart.Paint;
{$ELSE}
procedure TBIChart.WMPaint(var Message: TWMPaint);
{$ENDIF}
begin
  CheckPendingData;
  inherited;
end;

procedure TBIChart.SetDataDirect(const Value: TDataItem);
begin
  IDirtyData:=Value;

  {$IFDEF FMX}
  Repaint;
  {$ELSE}
  Invalidate;
  {$ENDIF}
end;

procedure TBIChart.SetOptions(const Value: TBIChartOptions);
begin
  FOptions.Assign(Value);
end;

function TBIChart.GetChart:TBITChart;
begin
  if DirectChart=nil then
     CreateChart;

  result:=DirectChart;
end;

procedure TBIChart.Loaded;
var tmp : TDataArray;
begin
  Options.Loaded;

  if Data<>nil then
  begin
    SetLength(tmp,1);
    tmp[0]:=Data;

    Options.Items.Loaded(GuessRealData(tmp));
  end;

  inherited;

  SetDataDirect(Data);

  // Pending: Try to re-link existing Series with Items properties,
  // to reuse them instead of destroying and recreating the series

  if not IsDesigning then
     {$IFNDEF FPC}
     Padding.Top:=0; // <-- temporary workaround to enable mouse drag of TBIChart at design-time
     {$ENDIF}
end;

procedure TBIChart.ReadState(Reader: TReader);
var tmpChart : TChart;
begin
  tmpChart:=DirectChart;

  if Assigned(tmpChart) and
     (not (csLoading in tmpChart.ComponentState))
     and (not (csAncestor in tmpChart.ComponentState)) then
       tmpChart.Free;

  inherited;

  Chart;

  {
  if Chart<>nil then
     FixDesigntime(Chart);
  }
end;

procedure AssociateSeries(const ASeries:TChartSeries; const AData:TDataItem);
begin
  {$IFDEF HASTAGOBJECT}
  ASeries.TagObject:=AData;
  {$ELSE}
  ASeries.Tag:=ObjectToTag(AData);
  {$ENDIF}
end;

function TBIChart.CreateSeries(const X,Y:TDataItem; const AClass:TChartSeriesClass):TChartSeries;
begin
  result:=nil;

  if X=nil then
  begin
    if Y=nil then
       Exit
    else
    begin
      result:=Chart.NewSeries(Y.Count);
      result.Title:=Y.Name;

      AssociateSeries(result,Y);
    end;

    {$IFDEF TEEPRO}
    result.GetHorizAxis.Texts.Style:=talAuto;
    {$ELSE}
    result.GetHorizAxis.LabelStyle:=talAuto;
    {$ENDIF}
  end
  else
  if Y<>nil then
  begin
    if AClass=nil then
       if (Chart.Series2D=nil) and (Options.SeriesDirection=TBISeriesDirection.Horizontal) then
         result:=Chart.NewSeries(THorizBarSeries)
      else
         result:=Chart.NewSeries(X.Name,Y.Name)
    else
    begin
      result:=Chart.NewSeries(AClass);
      result.XValues.Order:=loNone;
    end;
    result.Title:=Y.Name;

    result.NotMandatoryValueList.DateTime:=X.Kind=dkDateTime;

    AssociateSeries(result,Y);

    {$IFDEF TEEPRO}
    result.GetHorizAxis.Texts.Style:=talValue;
    {$ELSE}
    result.GetHorizAxis.LabelStyle:=talValue;
    {$ENDIF}
  end;
end;

//type
//  TDataItemAccess=class(TDataItem);

procedure TBIChart.DirectRefresh;

  {$IFDEF TEEPRO}
  (*
  procedure AddCursorTool;
  var tmp : TCursorTool;
  begin
    tmp:=TCursorTool.Create(Owner);
    tmp.Style:=TCursorToolStyle.cssVertical;
    tmp.Pen.Color:=OperaPalette[4];
    tmp.Pen.Width:=2;
    tmp.FollowMouse:=True;

    Tools.Add(tmp);
  end;
  *)
  {$ENDIF}

  // We only have text data. Nothing numeric.
  // So, chart an histogram (distribution frequency)
  procedure AddText(const AText:TDataItem);
  var tmpS: TSummary;
      tmpBy : TGroupBy;
      tmpD : TDataItem;
  begin
    tmpS:=TSummary.Create(nil);
    try
      tmpS.Measures.Add(AText,TAggregate.Count);
      tmpBy:=tmpS.By.Add(AText);

      tmpBy.Histogram.NumBins:=9;  // ABC DEF GHI JKL MNO PQR STU VWX YZ
      tmpBy.Histogram.Active:=True;

      tmpD:=tmpS.Calculate;

      Options.Items.Guess(tmpD.Items.AsArray);

      if Options.Items.Y<>nil then
         AddXY(Options.Items);

      Options.Items.Clear;
    finally
      tmpS.Free;
    end;
  end;

  function MeasuresOf(const AItems:TDataArray):Integer;
  var tmp : TDataItem;
  begin
    result:=0;

    for tmp in AItems do
        if IsMeasure(tmp) then
             Inc(result);
  end;

  function LastSubItemsOf(const AData:TDataItem):TDataArray;
  var tmp : TDataItem;
  begin
    tmp:=AData;

    while tmp.AsTable do
       if (tmp.Items.Count=1) and tmp.Items[0].AsTable then
          tmp:=tmp.Items[0]
       else
          break;

    result:=tmp.Items.AsArray;
  end;

  {$IFDEF TEEPRO}
  function HasXYZColumns:Boolean;
  var X,Y,Z : TDataItem;
  begin
    Options.Items.GetXYZ(X,Y,Z);
    result:=(X<>nil) and (Y<>nil) and (Z<>nil) and
            SameText(X.Name,'X') and SameText(Y.Name,'Y') and SameText(Z.Name,'Z');
  end;
  {$ENDIF}

  function GuessRealMode:TBIChartMode;
  begin
    {$IFDEF TEEPRO}
    if Options.Items.CanGeographic then // <-- Try first Geographic, then others
       result:=TBIChartMode.Geographic
    else
    if Options.Items.CanFinancial then
       result:=TBIChartMode.Financial
    else
    if HasXYZColumns and Options.Items.CanXYZ then
       result:=TBIChartMode.ThreeD
    else
    if Options.Items.CanThreeD and (Data<>nil) and (Data.Count>32) and
       ((Options.Items.X=nil) or (Options.Items.X.Kind<>dkDateTime)) and
       ((Options.Items.Group<>nil) or
        ((Options.Items.Y<>nil) and Options.Items.Y[0].AsTable)) then
       result:=TBIChartMode.ThreeD
    else
    {$ENDIF}
       result:=TBIChartMode.XY;
  end;

  {$IFDEF TEEPRO}
  procedure TryGrid3D;
  var tmpX,
      tmpY,
      tmpZ : TDataItem;
  begin
    if Options.Items.Y.Count>3 then
       TThreeDChart.CreateGridTable(Chart,Options.Items.Y,Options.FDirection)
    else
    begin
      tmpX:=Options.Items.X;

      if tmpX=nil then
         tmpX:=Options.Items.Text;

      if Options.Items.Y<>nil then
         tmpY:=Options.Items.Y[0]
      else
         tmpY:=nil;

      tmpZ:=Options.Items.Z;

      if tmpZ=nil then
         if Options.Items.Y.Count>1 then
            tmpZ:=Options.Items.Y[1];

      if (tmpX<>nil) and (tmpY<>nil) and (tmpZ<>nil) then
         if Options.Items.CanXYZ then
            TThreeDChart.CreateGrid3D(Chart,tmpX,tmpY,tmpZ,Options.Direction)
         else
            Chart.CreateMulti2D(tmpX,tmpY,tmpZ,Options.Direction)
    end;
  end;

  procedure TryXYZ;
  var X,Y,Z : TDataItem;
  begin
    Options.Items.GetXYZ(X,Y,Z);
    TThreeDChart.CreateXYZ(Chart,X,Y,Z,Index,HasXYZColumns);
  end;

  procedure TryGeo;
  var tmpY,
      tmpText : TDataItem;
  begin
    if Options.Items.Y.Count>0 then
       tmpY:=Options.Items.Y[0]  // multiple Geo values on multiple series???
    else
       tmpY:=nil;

    tmpText:=Options.Items.Text;

    if tmpText=nil then
       tmpText:=Options.Items.X
    else
    if tmpY=nil then
       tmpY:=Options.Items.X;

    TGeoChart.Fill(Chart,tmpY,tmpText,Options.Items.FGeoContext);
  end;
  {$ENDIF}

  procedure CalcRealMode3D;
  begin
    if Options.XYZMode=TBIChart3DMode.Automatic then
    begin
      if HasXYZColumns then
         RealMode3D:=TBIChart3DMode.XYZ
      else
      if Options.Items.CanXYZ then
         if Options.Items.Y.Count>3 then
            RealMode3D:=TBIChart3DMode.Table // <-- priority is Table3D
         else
         if Options.Items.Y[0].Count<3 then
            RealMode3D:=TBIChart3DMode.Grid // <-- priority is Grid3D
         else
            RealMode3D:=TBIChart3DMode.XYZ
      else
         RealMode3D:=TBIChart3DMode.Grid;

      if RealMode3D=TBIChart3DMode.Grid then
         Options.Items.MoveXToY;
    end
    else
      RealMode3D:=Options.XYZMode;
  end;

  procedure CalcRealMode;
  begin
    RealMode:=TBIChartMode.Automatic;

    case Options.Mode of
     TBIChartMode.Automatic: RealMode:=GuessRealMode;

     TBIChartMode.Financial: if Options.Items.CanFinancial then
                                RealMode:=TBIChartMode.Financial;

        TBIChartMode.ThreeD: if Options.Items.CanThreeD then
                                RealMode:=TBIChartMode.ThreeD;

    TBIChartMode.Geographic: if Options.Items.CanGeographic then
                                RealMode:=TBIChartMode.Geographic;
    else
      RealMode:=Options.Mode;
    end;
  end;

var Old : String;
begin
  if csLoading in ComponentState then
     Exit;

  CalcRealMode;
  if RealMode=TBIChartMode.Automatic then
     RealMode:=TBIChartMode.XY;

  Old:=Chart.Title.Caption;
  Clear;
  Chart.Title.Caption:=Old;

  Chart.View3DOptions.Orthogonal:=True;

  Chart.ShowHideAxesWalls(True);
  if Options.SeriesDirection=TBISeriesDirection.Horizontal then
     TBITChartAccess(Chart).DefaultXYSeries:=THorizBarSeries
  else if Options.SeriesDirection=TBISeriesDirection.Vertical then
     TBITChartAccess(Chart).DefaultXYSeries:=TBarSeries;

  {$IFDEF TEEPRO}
  if RealMode=TBIChartMode.Financial then
  begin
    Chart.ClearTitles;
    TFinancialChart.Fill(Chart,Options.Items.Y,Options.Items.X);

    if Options.Legend=TBIChartLegend.Automatic then
       Chart.Legend.Hide;
  end
  else
  if RealMode=TBIChartMode.ThreeD then
  begin
    CalcRealMode3D;

    if Options.Items.CanXYZ and (RealMode3D=TBIChart3DMode.XYZ) then
       TryXYZ
    else
       TryGrid3D;
  end
  else
  if RealMode=TBIChartMode.Geographic then
     TryGeo
  else
  {$ENDIF}
  if Options.Items.Y=nil then
  begin
    if Options.Items.Text<>nil then
       AddText(Options.Items.Text);
  end
  else
    AddXY(Options.Items);

  Options.Finish;
end;

procedure TBIChart.ExchangeXY;
begin
  Options.Items.ExchangeXY;
  DirectRefresh;
end;

procedure TBIChart.ExchangeYZ;
begin
  Options.Items.ExchangeYZ;
  DirectRefresh;
end;

procedure TBIChart.ExchangeXZ;
begin
  Options.Items.ExchangeXZ;
  DirectRefresh;
end;

procedure TBIChart.FillSeries(const ASeries:TChartSeries; const X,Y,AText:TDataItem);

  function RealKind(const AData:TDataItem):TDataKind;
  begin
    if AData.AsTable and (AData.Items.Count>0) then
       result:=RealKind(AData.Items[0])
    else
       result:=AData.Kind;
  end;

  function RealTable(const AData:TDataItem):TDataItem;
  begin
    if AData.AsTable and (AData.Items.Count>0) then
       if AData.Items[0].AsTable then
          result:=RealTable(AData.Items[0])
       else
          result:=AData
    else
       result:=AData;
  end;

  procedure FillOneSeries(const ASeries:TChartSeries; const AData:TDataItem);

  var Rows:TList<TInteger>;

    procedure AddValue(const APosition:TInteger);
    var Point:Integer;
        tmpYVal : TChartValue;
        tmpLabel : String;
    begin
      tmpYVal:=TBITChart.GetValue(AData,APosition);

      if (AText<>nil) and (APosition>=0) and (APosition<AText.Count) then
         tmpLabel:=AText.DataToString(APosition);

      if X=nil then
         Point:=ASeries.Add(tmpYVal,tmpLabel)
      else
         Point:=ASeries.AddXY(TBITChart.GetValue(X,APosition),tmpYVal,tmpLabel);

      if (Rows<>nil) and (Point>=0) then
         Rows.Insert(Point,APosition);

      ApplyPointColor(ASeries,Options.Items.Colors,APosition,Point);
    end;

  var t : TLoopInteger;
  begin
    Rows:=StartRows(ASeries);
    if Rows<>nil then
       if Index=nil then Rows.Capacity:=AData.Count else Rows.Capacity:=Length(Index);

    if Index=nil then
       if ASeries.YMandatory then
          for t:=0 to AData.Count-1 do
              AddValue(t)
       else
          for t:=AData.Count-1 downto 0 do
              AddValue(t)
    else
       if ASeries.YMandatory then
          for t:=Low(Index) to High(Index) do
              AddValue(Index[t])
       else
          for t:=High(Index) downto Low(Index) do
              AddValue(Index[t])
  end;

  procedure FillTable(const Y:TDataItem);
  var t : TLoopInteger;
      tmpS2 : TChartSeries;
  begin
    FillOneSeries(ASeries,Y.Items[0]);
    ASeries.Title:=Y.Items[0].Name;
    ASeries.ColorEachPoint:=False;

    for t:=1 to Y.Items.Count-1 do
    begin
      tmpS2:=Chart.NewSeries(TChartSeriesClass(ASeries.ClassType));

      tmpS2.ColorEachPoint:=False;
      tmpS2.Marks.Style:=ASeries.Marks.Style;

      FillOneSeries(tmpS2,Y.Items[t]);
      tmpS2.Title:=Y.Items[t].Name;
    end;

    Chart.Legend.Title.Caption:=Y.Name;
  end;

var tmpLabel : String;
    t : TLoopInteger;
    tmpYVal : TChartValue;
    tmpY : TDataItem;
    tmpMap : TBooleanMap;
begin
  if Y<>nil then
     ASeries.MandatoryValueList.DateTime:=RealKind(Y)=dkDateTime;

  tmpLabel:='';

  ASeries.BeginUpdate;
  try
    if Y=nil then
    begin
      if AText<>nil then
      begin
        AText.Load;

        if AText.Kind=TDataKind.dkBoolean then
        begin
          tmpMap:=TBooleanMap(AText.DataMap);

          ASeries.Add(tmpMap.Map[1],BoolToStr(True,True));
          ASeries.Add(tmpMap.Map[0],BoolToStr(False,True));
        end
        else
        if AText.Kind=TDataKind.dkText then // <-- Histogram?
           for t:=0 to AText.DataMap.Count-1 do
           begin
             tmpLabel:=TTextMap(AText.DataMap)[t];
             tmpYVal:=AText.DataMap.Map[t];
             ASeries.Add(tmpYVal,tmpLabel);
           end;
      end;
    end
    else
    begin
      Y.Load;

      if AText<>nil then
         AText.Load;

      if X<>nil then
         X.Load;

      tmpY:=RealTable(Y);

      if tmpY.AsTable then
         FillTable(tmpY)
      else
         FillOneSeries(ASeries,tmpY);
    end;
  finally
    ASeries.EndUpdate;
  end;
end;

type
  TSeriesAccess=class(TChartSeries);

procedure TBIChart.AddItemsCount(const AMain:TDataItem);
var tmpS : TChartSeries;
    t : Integer;
    tmp : TDataItem;
begin
  tmpS:=Chart.NewSeries(THorizBarSeries);
  tmpS.ColorEachPoint:=True;
  tmpS.Title:=AMain.FullName;
  tmpS.Marks.Style:=smsValue;

  Chart.Title.Caption:=AMain.FullName;
  Chart.Legend.Hide;

  tmpS.BeginUpdate;
  try
    for t:=0 to AMain.Items.Count-1 do
    begin
      tmp:=AMain.Items[t];

      tmp.Load;
      if (not tmp.AsTable) and (tmp.Count=0) then
         tmpS.Add(tmp.Items.Count,tmp.Name)
      else
         tmpS.Add(tmp.Count,tmp.Name);
    end;
  finally
    tmpS.EndUpdate;
  end;
end;

function TBIChart.TryOthers(const Items:TBIChartItems):Boolean;
var Labels,Values : TDataItem;
    Kind : TChartSeriesClass;
    Pie,Auto : Boolean;
    Rows,Grouped : TArray<Integer>;
    I,Keep : Integer;
    Small : Double;
    Caption : String;
    Series : TChartSeries;
    Points : TList<TInteger>;
    Point : Integer;

  procedure AddOthers;
  begin
    Point:=Series.Add(Small,Caption,{$IFDEF FMX}$FF909090{$ELSE}$00909090{$ENDIF});
    if (Points<>nil) and (Point>=0) then Points.Insert(Point,-1);
  end;

begin
  result:=False;
  if (Options.Others=TBIChartOthers.No) or (Length(Items.Y)<>1) or
     (Items.X<>nil) or (Items.Group<>nil) or (Items.Text=nil) or
     (Chart.SeriesCount<>0) then
     Exit;

  Labels:=Items.Text;
  Values:=Items.Y[0];
  Auto:=Options.Others=TBIChartOthers.Automatic;
  if IsDatePart(Labels) then
     Exit;

  Kind:=Chart.Series2D;
  if Kind=nil then
     Kind:=TBarSeries; // Automatic XY uses vertical or horizontal bars below 100 points.
  Pie:=Kind.InheritsFrom(TPieSeries);
  if not Pie and (Kind<>TBarSeries) and (Kind<>THorizBarSeries) then
     Exit;

  if not TBIChartOthersCalculator.TryGroup(Labels,Values,Index,Pie,Auto,Rows,Grouped,Small,Caption) then
     Exit;

  Keep:=Length(Rows);
  Series:=Chart.NewSeries(Keep+1);
  Series.Title:=Values.Name;
  AssociateSeries(Series,Values);
  Chart.SetAxesTitles(Series,Labels.Name,Series.Title);
  Series.BeginUpdate;
  try
    Points:=StartRows(Series);
    FVisibleRows:=Copy(Rows);
    if not Series.YMandatory then
    begin
      // Horizontal bars are filled bottom-up, as in FillOneSeries.
      AddOthers;
      for I:=0 to Keep-1 do
         FVisibleRows[I]:=Rows[Keep-1-I];
    end;
    for I in FVisibleRows do
    begin
      Point:=Series.Add(Values.NumberAt(I),Labels.DataToString(I));
      ApplyPointColor(Series,Items.Colors,I,Point);
      if (Points<>nil) and (Point>=0) then Points.Insert(Point,I);
    end;
    if Series.YMandatory then
       AddOthers;
    FOtherRows:=Grouped;
  finally
    Series.EndUpdate;
  end;
  result:=True;
end;

procedure TBIChart.AddXY(const AItems:TBIChartItems);
var SingleCategorySeries:Boolean;

  function IsPercentageComposition: Boolean;
  var Columns : TDataArray;
      Item : TDataItem;
      Row : TLoopInteger;
      Value, Total : Double;
  begin
    result:=False;
    if Chart.SeriesCount<2 then
       Exit;

    Columns:=AItems.Y;
    if (Length(Columns)=1) and Columns[0].AsTable then
    begin
      Item:=Columns[0];
      while (Item.Items.Count>0) and Item.Items[0].AsTable do
          Item:=Item.Items[0];
      Columns:=Item.Items.AsArray;
    end;

    if Length(Columns)<>Chart.SeriesCount then
       Exit;

    for Item in Columns do
        if Item.AsTable or (Item.NumericValues<>TNumericData.Percentages) or
           (Item.Count<>Columns[0].Count) then
           Exit;

    for Row:=0 to Columns[0].Count-1 do
    begin
      Total:=0;
      for Item in Columns do
      begin
        if Item.Missing[Row] then
           Exit;

        Value:=Item.NumberAt(Row);
        if (Value<0) or (Value>100) then
           Exit;
        Total:=Total+Value;
      end;
      if Abs(Total-100)>1E-4 then
         Exit;
    end;

    result:=Columns[0].Count>0;
  end;

  function IsScatterPair:Boolean;
  var X,Y : TDataItem;
      Row : TLoopInteger;
      Previous,Value : Double;
      Rises,Falls : Boolean;
  begin
    result:=False;
    if (Chart.Series2D<>nil) or (AItems.Text<>nil) or
       (AItems.X=nil) or (Length(AItems.Y)<>1) then
       Exit;

    X:=AItems.X;
    Y:=AItems.Y[0];
    if X.AsTable or Y.AsTable or (X.Parent=nil) or (X.Parent<>Y.Parent) or
       (X.Parent.Items.Count<>2) or (X.Count<>Y.Count) or (X.Count<3) or
       not (X.Kind in [dkSingle,dkDouble]) or not (Y.Kind in [dkSingle,dkDouble]) then
       Exit;

    if X.Missing[0] then
       Exit;

    Previous:=X.NumberAt(0);
    Rises:=False;
    Falls:=False;
    for Row:=1 to X.Count-1 do
    begin
      if X.Missing[Row] then
         Exit;

      Value:=X.NumberAt(Row);
      Rises:=Rises or (Value>Previous);
      Falls:=Falls or (Value<Previous);
      if Rises and Falls then
         Exit(True);

      Previous:=Value;
    end;
  end;

  procedure AddByRows;
  var tmpS : TChartSeries;
      t    : Integer;
      tmpX : String;
      tmpY : TDataItem;
  begin
    if AItems.Colors<>nil then AItems.Colors.Load;
    if TryOthers(AItems) then
       Exit;

    if IsScatterPair then
    begin
      tmpS:=CreateSeries(AItems.X,AItems.Y[0],TPointSeries);
      TPointSeries(tmpS).Pointer.HorizSize:=2;
      TPointSeries(tmpS).Pointer.VertSize:=2;
    end
    else
      tmpS:=CreateSeries(AItems.X,AItems.Y[0]);

    tmpX:='';

    if AItems.Text<>nil then
       tmpX:=AItems.Text.Name;

    if tmpX='' then
       if AItems.X<>nil then
          tmpX:=AItems.X.Name;

    Chart.SetAxesTitles(tmpS,tmpX,tmpS.Title);

    FillSeries(tmpS,AItems.X,AItems.Y[0],AItems.Text);

    if SingleCategorySeries and (tmpS is TCustomBarSeries) then
       tmpS.Marks.Style:=smsValue;

    if Length(AItems.Y)>1 then
    begin
      TSeriesAccess(tmpS).SetDefaultColor;

      for t:=Low(AItems.Y)+1 to High(AItems.Y) do
      begin
        tmpY:=AItems.Y[t];

        if tmpY.Kind.IsNumeric then
        begin
          tmpS:=CreateSeries(AItems.X,tmpY);
          TSeriesAccess(tmpS).SetDefaultColor;

          FillSeries(tmpS,AItems.X,tmpY,AItems.Text);
        end;
      end;

      // Clear Title because there are more than one series

      if tmpS.YMandatory then
         tmpS.GetVertAxis.Title.Caption:=''
      else
         tmpS.GetHorizAxis.Title.Caption:='';
    end;
  end;

  procedure AddByGroup;
  var Groups : TDictionary<String,Integer>;
      Buckets : TObjectList<TList<Integer>>;
      Names : TList<String>;
      Original : TCursorIndex;
      Key : String;
      I,J,K,First,Count,Row : Integer;
  begin
    Original:=Index;
    Groups:=TDictionary<String,Integer>.Create;
    Buckets:=TObjectList<TList<Integer>>.Create;
    Names:=TList<String>.Create;
    try
      AItems.Group.Load;
      if Original=nil then Count:=AItems.Group.Count else Count:=Length(Original);
      for I:=0 to Count-1 do
      begin
        if Original=nil then Row:=I else Row:=Original[I];
        Key:=AItems.Group.DataToString(Row);
        if not Groups.TryGetValue(Key,J) then
        begin
          J:=Names.Add(Key);
          Groups.Add(Key,J);
          Buckets.Add(TList<Integer>.Create);
        end;
        Buckets[J].Add(Row);
      end;
      Index:=nil;
      for J:=0 to Buckets.Count-1 do
      begin
        SetLength(Index,Buckets[J].Count);
        for K:=0 to High(Index) do Index[K]:=Buckets[J][K];
        First:=Chart.SeriesCount;
        AddByRows;
        for K:=First to Chart.SeriesCount-1 do
        begin
          Chart[K].ColorEachPoint:=False;
          if Length(AItems.Y)=1 then Chart[K].Title:=Names[J]
          else Chart[K].Title:=Names[J]+' - '+Chart[K].Title;
        end;
      end;
    finally
      Index:=Original;
      Names.Free;
      Buckets.Free;
      Groups.Free;
    end;
  end;

  procedure AddByColumns(const AMain:TDataItem);


  var tmpS : TChartSeries;
      t,
      tt : Integer;
      tmp,
      tmpX : TChartValue;
      tmpY : TDataItem;
      Row,Count : Integer;
      Points:TList<TInteger>;
  begin
    if Index=nil then Count:=AMain.Count else Count:=Length(Index);
    tmpX:=0;

    if (AMain.Count=0) and (AMain.Items.Count>0) then
       AddItemsCount(AMain)
    else
    for Row:=0 to Count-1 do
    begin
      if Index=nil then t:=Row else t:=Index[Row];
      tmpS:=Chart.NewSeries(AItems.Y.Count);
      Points:=StartRows(tmpS);

      if AItems.Text<>nil then
         tmpS.Title:=AItems.Text.DataToString(t);

      if AItems.X<>nil then
         tmpX:=TBITChart.GetValue(AItems.X,t);

      tmpS.BeginUpdate;
      try
        for tt:=0 to AItems.Y.Count-1 do
        begin
          tmpY:=AItems.Y[tt];

          tmp:=TBITChart.GetValue(tmpY,t);

          if AItems.X=nil then
             tmpS.Add(tmp,tmpY.Name)
          else
             tmpS.AddXY(tmpX,tmp,tmpY.Name);
          if Points<>nil then Points.Add(t);
        end;
      finally
        tmpS.EndUpdate;
      end;
    end;
  end;

var tmp : TBIChartDirection;
    tmpData : TDataItem;
begin
  tmpData:=AItems.Y[0].Parent;

  SingleCategorySeries:=(AItems.Group=nil) and (AItems.X=nil) and
                        (AItems.Text<>nil) and (AItems.Text.Kind=dkText) and
                        (AItems.Y.Count=1) and AItems.Y[0].Kind.IsNumeric;

  if SingleCategorySeries then
     tmp:=TBIChartDirection.Rows
  else
     tmp:=Options.Direction;

  if tmp=TBIChartDirection.Automatic then
     if ((AItems.X<>nil) and (AItems.X.Kind=dkDateTime)) or
        (tmpData.Count>AItems.Y.Count) then
        tmp:=TBIChartDirection.Rows
     else
        tmp:=TBIChartDirection.Columns;

  RealDirection:=tmp;
  if tmp=TBIChartDirection.Rows then
  begin
    if AItems.Group<>nil then
       AddByGroup
    else
    begin
      AddByRows;
      IPercentComposition:=IsPercentageComposition;
    end;
  end
  else
     AddByColumns(tmpData);
end;

function TBIChart.GuessRealData(const AData:TDataArray):TDataArray;
var tmp : TDataItem;
begin
  if AData.Count=1 then
  begin
    tmp:=LastUniqueTable(AData[0]);

    if tmp.AsTable then
       result:=tmp.Items.AsArray
    else
    begin
      if (tmp.Kind=TDataKind.dkUnknown) and (tmp.Items.Count>0) then
      begin
        if IDataInfo=nil then
           IDataInfo:=TDataInfo.Create(tmp)
        else
           IDataInfo.Data:=tmp;

        result:=IDataInfo.Items.AsArray;
      end
      else
      begin
        SetLength(result,1);
        result[0]:=tmp;
      end;
    end
  end
  else
    result:=AData;
end;

procedure TBIChart.Fill(const AData:TDataArray);

  function TablesParent:TDataItem;
  var Item,Parent : TDataItem;
      Items : TDataArray;
  begin
    result:=nil;
    if Options.Mode<>TBIChartMode.Automatic then
       Exit;

    Items:=AData;
    if (Length(Items)=1) and (Items[0].Kind=dkUnknown) and (not Items[0].AsTable) then
       Items:=Items[0].Items.AsArray;

    if Length(Items)<2 then
       Exit;

    Parent:=Items[0].Parent;
    if (Parent=nil) or Parent.AsTable or (Parent.Items.Count<>Length(Items)) then
       Exit;

    for Item in Items do
        if (not Item.AsTable) or (Item.Parent<>Parent) then
           Exit;

    result:=Parent;
  end;

var Parent : TDataItem;
begin
  Options.Items.Clear;
  if FPointRows<>nil then FPointRows.Clear;

  if AData.Count>0 then
  begin
    Parent:=TablesParent;
    if Parent=nil then
    begin
      {$IFDEF TEEPRO}
      if TryGeometry(AData) then Exit;
      {$ENDIF}
      Options.Items.Guess(GuessRealData(AData));
      DirectRefresh;
    end
    else
    begin
      RealMode:=TBIChartMode.XY;
      Clear;
      AddItemsCount(Parent);
    end;
  end
end;

{$IFNDEF FPC}
procedure TBIChart.Fill(const Map:TDataMap; const Text:TGetText=nil);
var tmpS : TChartSeries;
       t : TLoopInteger;
begin
  tmpS:=Chart.NewSeries(Map.Count);
  Chart.SetAxesTitles(tmpS,'','Count');

  tmpS.BeginUpdate;
  try
    if Assigned(Text) then
       for t:=0 to Map.Count-1 do
           tmpS.Add(Map.Map[t],Text(t))
    else
       for t:=0 to Map.Count-1 do
           tmpS.Add(Map.Map[t]);

  finally
    tmpS.EndUpdate;
  end;
end;
{$ENDIF}

procedure TBIChart.Fill(const AHistogram: THistogram; const ASource:TDataItem);
var tmpData : TDataItem;
begin
  tmpData:=AHistogram.Calculate(ASource);
  try
    Fill(tmpData.Items);
  finally
    tmpData.Free;
  end;
end;

procedure TBIChart.Fill(const ACursor:TDataCursor; const AItems:TDataArray=nil);
begin
  Index:=ACursor.Index;
  if FPointRows<>nil then FPointRows.Clear;

  if ACursor.Count>0 then
     if AItems=nil then
        if ACursor.DataItems=nil then
           Fill(ACursor.Data.Items.AsArray)
        else
           Fill(ACursor.DataItems)
     else
        Fill(AItems);
end;

procedure TBIChart.Fill(const ASummary: TSummary);
var tmpData : TDataItem;
begin
  tmpData:=ASummary.Calculate;
  try
    Fill(tmpData.Items);
  finally
    tmpData.Free;
  end;
end;

procedure TBIChart.Fill(const AItems: TDataItems);
begin
  Fill(AItems.AsArray);
end;

procedure TBIChart.SplitAxes(const Vertical:Boolean);
var t : Integer;
    tmp : TChartAxis;
    tmpC : Integer;
    tmpSize : Single;
begin
  tmpC:=Chart.SeriesCount;

  tmpSize:=0.9*(100/tmpC);

  for t:=1 to tmpC-1 do
  begin
    if Vertical then
       Chart[t].VertAxis:=TVertAxis.aCustomVertAxis
    else
       Chart[t].HorizAxis:=THorizAxis.aCustomHorizAxis;

    tmp:=Chart.CustomAxes.Add {$IFNDEF TEEPRO}as TChartAxis{$ENDIF};

    tmp.Horizontal:=not Vertical;
    tmp.StartPosition:=t*(100/tmpC);

    if t=tmpC-1 then
       tmp.EndPosition:=100
    else
       tmp.EndPosition:=tmp.StartPosition+tmpSize;

    tmp.Title.Caption:=Chart[t].Title;
    tmp.Title.Font.Style:=[TFontStyle.fsBold];

    if Vertical then
       Chart[t].CustomVertAxis:=tmp
    else
       Chart[t].CustomHorizAxis:=tmp;

    if t<tmpC-1 then
       Chart.AddLine(tmp);
  end;

  if Vertical then
     tmp:=Chart[0].GetVertAxis
  else
     tmp:=Chart[0].GetHorizAxis;

  tmp.EndPosition:=tmpSize;
  tmp.Title.Caption:=Chart[0].Title;

  Chart.AddLine(tmp);
end;

procedure TBIChart.SetTwoAxes;
var t,
    tmpMid : Integer;
    tmpY : Boolean;
begin
  tmpMid:=Chart.SeriesCount div 2;

  tmpY:=Chart[0].YMandatory;

  for t:=0 to tmpMid-1 do
      if tmpY then
         Chart[t].VertAxis:=TVertAxis.aLeftAxis
      else
         Chart[t].HorizAxis:=THorizAxis.aBottomAxis;

  for t:=tmpMid to Chart.SeriesCount-1 do
      if tmpY then
         Chart[t].VertAxis:=TVertAxis.aRightAxis
      else
         Chart[t].HorizAxis:=THorizAxis.aTopAxis;

  if Chart.SeriesCount=2 then
  begin
    if tmpY then
       Chart.Axes.Right.Title.Caption:=Chart[1].Title
    else
       Chart.Axes.Top.Title.Caption:=Chart[1].Title;
  end;
end;

{ TBIChartItems }

procedure TBIChartItems.Clear;
begin
  X:=nil;
  Y:=nil;
  Z:=nil;
  Colors:=nil;
  Text:=nil;
  Group:=nil;
end;

procedure TBIChartItems.ReadColors(Reader: TReader);
begin
  IColors:=Reader.ReadString;
end;

procedure TBIChartItems.ReadGroup(Reader: TReader);
begin
  IGroup:=Reader.ReadString;
end;

procedure TBIChartItems.ReadText(Reader: TReader);
begin
  IText:=Reader.ReadString;
end;

procedure TBIChartItems.ReadX(Reader: TReader);
begin
  IX:=Reader.ReadString;
end;

procedure TBIChartItems.ReadY(Reader: TReader);
var L : Integer;
begin
  IY:=nil;
  L:=0;

  Reader.ReadListBegin;

  while not Reader.EndOfList do
  begin
    SetLength(IY,L+1);
    IY[L]:=Reader.ReadString;
    Inc(L);
  end;

  Reader.ReadListEnd;
end;

procedure TBIChartItems.ReadZ(Reader: TReader);
begin
  IZ:=Reader.ReadString;
end;

procedure TBIChartItems.WriteColors(Writer: TWriter);
begin
  Writer.WriteString(Colors.Name);
end;

procedure TBIChartItems.WriteGroup(Writer: TWriter);
begin
  Writer.WriteString(Group.Name);
end;

procedure TBIChartItems.WriteText(Writer: TWriter);
begin
  Writer.WriteString(Text.Name);
end;

procedure TBIChartItems.WriteX(Writer: TWriter);
begin
  Writer.WriteString(X.Name);
end;

procedure TBIChartItems.WriteY(Writer: TWriter);
var t : Integer;
begin
  Writer.WriteListBegin;

  for t:=0 to Y.Count-1 do
      Writer.WriteString(Y[t].Name);

  Writer.WriteListEnd;
end;

procedure TBIChartItems.WriteZ(Writer: TWriter);
begin
  Writer.WriteString(Z.Name);
end;

procedure TBIChartItems.DefineProperties(Filer: TFiler);
begin
  inherited;

  Filer.DefineProperty('X', ReadX, WriteX, X<>nil);
  Filer.DefineProperty('Z', ReadZ, WriteZ, Z<>nil);
  Filer.DefineProperty('Text', ReadText, WriteText, Text<>nil);
  Filer.DefineProperty('Group', ReadGroup, WriteGroup, Group<>nil);
  Filer.DefineProperty('Colors', ReadColors, WriteColors, Colors<>nil);
  Filer.DefineProperty('Y', ReadY, WriteY, Y<>nil);
end;

procedure TBIChartItems.ExchangeXY;
var tmp : TDataItem;
begin
  tmp:=X;

  if Y<>nil then
     X:=Y[0]
  else
     X:=nil;

  if tmp=nil then
     Y:=nil
  else
  if Y=nil then
     Y.Add(tmp)
  else
     Y[0]:=tmp;
end;

procedure TBIChartItems.ExchangeXZ;
var tmp : TDataItem;
begin
  tmp:=X;
  X:=Z;
  Z:=tmp;
end;

procedure TBIChartItems.ExchangeYZ;
var tmp : TDataItem;
begin
  tmp:=Z;

  if Y<>nil then
     Z:=Y[0]
  else
     Z:=nil;

  if tmp=nil then
     Y:=nil
  else
  if Y=nil then
     Y.Add(tmp)
  else
     Y[0]:=tmp;
end;

function TBIChartItems.CanFinancial:Boolean;
begin
  {$IFDEF TEEPRO}
  result:=TFinancialChart.Guess(Y);
  {$ELSE}
  result:=False;
  {$ENDIF}
end;

function TBIChartItems.CanGeoGraphic:Boolean;
begin
  {$IFDEF TEEPRO}
  if TStore.DefaultName='' then // <-- Registry is not configured, so exit
     Exit(False);

  if (X=nil) and (Y.Count>0) then
     result:=TGeoChart.Guess(Y[0],Text,FGeoContext)
  else
     result:=TGeoChart.Guess(X,Text,FGeoContext);
  {$ELSE}
  result:=False;
  {$ENDIF}
end;

function TBIChartItems.CanThreeD:Boolean;

  {$IFDEF TEEPRO}
  function CountThree3D:Integer;
  begin
    result:=0;

    if MapCount(X)>1 then
       Inc(result);

    if MapCount(Text)>1 then
       Inc(result);

    if MapCount(Group)>1 then
       Inc(result);

    if (Y<>nil) and (Y[0].Count>1) then
       Inc(result); // <-- just 1
  end;
  {$ENDIF}

begin
  {$IFDEF TEEPRO}
  result:=CanXYZ or (CountThree3D>2);
  {$ELSE}
  result:=False;
  {$ENDIF}
end;

function TBIChartItems.CanXYZ:Boolean;
begin
  result:=IsMeasure(X) and
          (Y<>nil) and
          IsMeasure(Z);

  if not result then
  begin
    result:=(Y.Count>=3); // and (Y[0].Count>1); // at least 3 cols, 2 rows

    if not result then
       result:=IsMeasure(X) and
               (Y.Count>=2);
  end;
end;

{ TBIChartOptions }

Constructor TBIChartOptions.Create(const AChart:TBIChart);
begin
  inherited Create;

  FItems:=TBIChartItems.Create;
  IChart:=AChart;
end;

Destructor TBIChartOptions.Destroy;
begin
  FItems.Free;
  inherited;
end;

procedure TBIChartOptions.ChangeSeries2D(const AClass: TChartSeriesClass;
  const AHorizontal, ALinePointer: Boolean);
begin
  IChart.Chart.ChangeSeries2D(AClass,AHorizontal,ALinePointer);
end;

procedure TBIChartOptions.Assign(Source: TPersistent);
var tmp : TBIChartOptions;
begin
  if Source is TBIChartOptions then
  begin
    tmp:=TBIChartOptions(Source);

    FDimensions:=tmp.FDimensions;
    FLegend:=tmp.FLegend;
    FMarks:=tmp.FMarks;
    FStacked:=tmp.FStacked;

    FDirection:=tmp.FDirection;
    FSeriesDirection:=tmp.FSeriesDirection;
    FTitle:=tmp.FTitle;
    FOthers:=tmp.FOthers;
    FMode:=tmp.FMode;
    FItems.Assign(tmp.FItems);
    FXYZMode:=tmp.FXYZMode;

    // Always force refresh
    IChart.DirectRefresh;
  end
  else
    inherited;
end;

procedure TBIChartOptions.Finish;
const
  MaxAutomaticBarMarks=24;

  procedure InitAllSeries;

    function CustomSeriesStack:TCustomSeriesStack;
    begin
      if (FStacked=TBIChartStacked.Automatic) and IChart.IPercentComposition then
         Exit(TCustomSeriesStack.cssStack100);

      case FStacked of
         TBIChartStacked.Yes: result:=TCustomSeriesStack.cssStack;
  TBIChartStacked.Stacked100: result:=TCustomSeriesStack.cssStack100;
       TBIChartStacked.Side,
     TBIChartStacked.SideAll: result:=TCustomSeriesStack.cssOverlap;
      else
        {TBIChartStacked.No:}
        result:=TCustomSeriesStack.cssNone;
      end;
    end;

    function CustomBarStack:TMultiBar;
    begin
      if (FStacked=TBIChartStacked.Automatic) and IChart.IPercentComposition then
         Exit(TMultiBar.mbStacked100);

      case FStacked of
          TBIChartStacked.No: result:=TMultiBar.mbNone;
         TBIChartStacked.Yes: result:=TMultiBar.mbStacked;
  TBIChartStacked.Stacked100: result:=TMultiBar.mbStacked100;
        TBIChartStacked.Side: result:=TMultiBar.mbSide;
     TBIChartStacked.SideAll: result:=TMultiBar.mbSideAll;
   TBIChartStacked.SelfStack: result:=TMultiBar.mbSelfStack;
      else
        result:=TMultiBar.mbSide;
      end;
    end;

    function PieStack:TMultiPie;
    begin
      case FStacked of
          TBIChartStacked.No: result:=TMultiPie.mpDisabled;

         {$IFDEF TEEPRO}
         TBIChartStacked.Yes: result:=TMultiPie.mpConcentric;
         {$ENDIF}
      else
         result:=TMultiPie.mpAutomatic;
      end;
    end;

  var tmp : TChartSeries;
  begin
    for tmp in IChart.Chart.SeriesList do
    begin
      if tmp is TCustomSeries then
      begin
        {$IFDEF TEEPRO}
        if tmp is TCustomStackSeries then
           TCustomStackSeriesAccess(tmp).Stacked:=CustomSeriesStack;

        if (tmp is TAreaSeries) and
           (TCustomStackSeriesAccess(tmp).Stacked<>cssStack) and
           (TCustomStackSeriesAccess(tmp).Stacked<>cssStack100) then
             tmp.Transparency:=20;
        {$ENDIF}

        // Lots of points? Make them single or small "dots"
        if tmp.Count>(IChart.Chart.Width {$IFDEF FMX}*0.5{$ELSE}div 2{$ENDIF}) then
           TCustomSeries(tmp).Pointer.Style:=TSeriesPointerStyle.psSmallDot;
      end
      else
      if tmp is TCustomBarSeries then
      begin
        TCustomBarSeries(tmp).MultiBar:=CustomBarStack;

        if (FMarks=TBIChartMarks.Automatic) and
           (tmp.Count>MaxAutomaticBarMarks) then
           tmp.Marks.Visible:=False;
      end
      else
      if tmp is TPieSeries then
         TPieSeries(tmp).MultiPie:=PieStack
      {$IFDEF TEEPRO}
      else
      begin
        TThreeDChart.FinishSeries(IChart.Chart,tmp,FStacked);

        if Legend=TBIChartLegend.Automatic then
           TThreeDChart.TryPaletteLegend(IChart.Chart,tmp);
      end;
      {$ENDIF}
      ;
    end;
  end;

begin
  if FMarks<>TBIChartMarks.Automatic then
     InitAllMarksVisible;

  InitAllSeries;
  if IChart.RealMode in [TBIChartMode.Automatic,TBIChartMode.XY] then
    IChart.ApplyAutoAxes;
  ApplyAutoColors;
  ApplyAutoLegend;

  FinishViewDimensions;
end;

procedure TBIChartOptions.FinishViewDimensions;
begin
  IChart.Chart.FinishViewDimensions;
end;

function TBIChartOptions.GetSeries2D: TChartSeriesClass;
begin
  result:=IChart.Chart.Series2D;
end;

function TBIChartOptions.GetSeries3D: TChartSeriesClass;
begin
  result:=IChart.Chart.Series3D;
end;

// This is needed to avoid setting IChart properties while loading or reading
// a TBIChart from a stream or form file.
function TBIChartOptions.Loading: Boolean;
begin
  result:=(csReading in IChart.ComponentState) or
          (csLoading in IChart.ComponentState);
end;

// Prepare IChart *before* series and data are added
procedure TBIChartOptions.Loaded;
begin
  if FDimensions=TBIChartDimensions.View2D then
  begin
    IChart.Chart.View3D:=False;
  end
  else
  if FDimensions<>TBIChartDimensions.Automatic then
  begin
    IChart.Chart.View3D:=True;
    IChart.Chart.View3DOptions.Orthogonal:=FDimensions=TBIChartDimensions.Orthogonal;
  end;

  if FLegend<>TBIChartLegend.Automatic then
     IChart.Chart.Legend.Visible:=FLegend=TBIChartLegend.Show;

  IChart.Chart.Series2D:=ISeries2D;
  IChart.Chart.Series3D:=ISeries3D;
end;

procedure TBIChartOptions.InitChartDimensions;
begin
  if FDimensions=TBIChartDimensions.View2D then
  begin
    IChart.Chart.View3D:=False;
    FinishViewDimensions;
  end
  else
  if FDimensions<>TBIChartDimensions.Automatic then
  begin
    IChart.Chart.View3D:=True;
    IChart.Chart.View3DOptions.Orthogonal:=FDimensions=TBIChartDimensions.Orthogonal;
    FinishViewDimensions;
  end
  else
  // Automatic
    IChart.DirectRefresh;
end;

procedure TBIChartOptions.SetDimensions(const Value: TBIChartDimensions);
begin
  if FDimensions<>Value then
  begin
    FDimensions:=Value;

    if not Loading then
       InitChartDimensions;
  end;
end;

procedure TBIChartOptions.SetDirection(const Value: TBIChartDirection);
begin
  if FDirection<>Value then
  begin
    FDirection:=Value;

    if not Loading then
       IChart.DirectRefresh;
  end;
end;

procedure TBIChartOptions.SetItems(const Value: TBIChartItems);
begin
  Items.Assign(Value);
end;

procedure TBIChartOptions.InitChartLegend;
begin
  if FLegend=TBIChartLegend.Automatic then
     IChart.DirectRefresh
  else
     IChart.Chart.Legend.Visible:=FLegend=TBIChartLegend.Show;
end;

procedure TBIChartOptions.InitChartTitle(Value:String);
begin
  if FTitle=TBIChartTitle.Automatic then
  begin
    if Value='' then
       if Items.Y.Count>0 then
          Value:=Items.Y[0].Name;

    IChart.Chart.Title.Caption:=Value;
  end;
end;

procedure TBIChartOptions.SetLegend(const Value: TBIChartLegend);
begin
  if FLegend<>Value then
  begin
    FLegend:=Value;

    if not Loading then
       InitChartLegend;
  end;
end;

procedure TBIChartOptions.InitAllMarksVisible;
var tmp : TChartSeries;
begin
  for tmp in IChart.Chart.SeriesList do
      tmp.Marks.Visible:=FMarks=TBIChartMarks.Show;
end;

procedure TBIChartOptions.InitChartMarks;
begin
  if FMarks=TBIChartMarks.Automatic then
     IChart.DirectRefresh
  else
     InitAllMarksVisible;
end;

procedure TBIChartOptions.SetMarks(const Value: TBIChartMarks);
begin
  if FMarks<>Value then
  begin
    FMarks:=Value;

    if not Loading then
       InitChartMarks;
  end;
end;

procedure TBIChartOptions.SetOthers(const Value:TBIChartOthers);
begin
  if FOthers<>Value then
  begin
    FOthers:=Value;
    if not Loading then
       IChart.DirectRefresh;
  end;
end;

procedure TBIChartOptions.SetMode(const Value: TBIChartMode);
begin
  if FMode<>Value then
  begin
    FMode:=Value;

    if not Loading then
       IChart.DirectRefresh;
  end;
end;

procedure TBIChartOptions.InitSeries2D;
begin
  if IChart.Chart.Series2D<>ISeries2D then
  begin
    IChart.Chart.Series2D:=ISeries2D;
    IChart.DirectRefresh;
  end;
end;

procedure TBIChartOptions.SetSeries2D(const Value: TChartSeriesClass);
begin
  ISeries2D:=Value;

  if not Loading then
     InitSeries2D;
end;

procedure TBIChartOptions.InitSeries3D;
begin
  {$IFDEF TEEPRO}
  if TThreeDChart.SetSeries3D(IChart.Chart,ISeries3D) then
     IChart.DirectRefresh;
  {$ELSE}
  IChart.Chart.Series3D:=ISeries3D;
  {$ENDIF}
end;

procedure TBIChartOptions.SetSeries3D(const Value: TChartSeriesClass);
begin
  ISeries3D:=Value;

  if not Loading then
     InitSeries3D;
end;

procedure TBIChartOptions.SetSeriesDirection(const Value: TBISeriesDirection);
begin
  if FSeriesDirection<>Value then
  begin
    FSeriesDirection:=Value;
    if Value=TBISeriesDirection.Automatic then
       TBITChartAccess(IChart.Chart).DefaultXYSeries:=TBarSeries;

    if not Loading then
       IChart.DirectRefresh;
  end;
end;

procedure TBIChartOptions.SetStacked(const Value: TBIChartStacked);
begin
  if FStacked<>Value then
  begin
    FStacked:=Value;

    if not Loading then
       // Pending: try to change to new stacked if <> automatic, without
       // forcing call to DirectRefresh
       IChart.DirectRefresh;
  end;
end;

procedure TBIChartOptions.SetTitle(const Value: TBIChartTitle);
begin
  if FTitle<>Value then
  begin
    FTitle:=Value;

    if not Loading then
       InitChartTitle;
  end;
end;

procedure TBIChartOptions.SetXYZMode(const Value: TBIChart3DMode);
begin
  if FXYZMode<>Value then
  begin
    FXYZMode:=Value;

    if not Loading then
       IChart.DirectRefresh;
  end;
end;

type
  TBITeeSource=class(TBIFileSource)
  protected
    function DoImportFile(const FileName:String):TDataArray; override;
    function DoImportStream(const AExtension:String; const AStream:TStream):TDataArray; override;
  public
    class function Supports(const Extension:String):Boolean; override;
  end;

{ TBITeeSource }

function TBITeeSource.DoImportFile(const FileName: String): TDataArray;
var tmp : TStream;
begin
  tmp:=TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    result:=DoImportStream('.'+TeeMsg_TeeExtension,tmp);
  finally
    tmp.Free;
  end;
end;

function TBITeeSource.DoImportStream(const AExtension: String;
                                     const AStream: TStream): TDataArray;
var tmp : TChart;
begin
  tmp:=TChart.Create(nil);
  try
    LoadChartFromStream(tmp,AStream);
    result:=[TChartData.From(tmp)];
  finally
    tmp.Free;
  end;
end;

class function TBITeeSource.Supports(const Extension: String): Boolean;
begin
  result:=SameText(Extension,'.'+TeeMsg_TeeExtension);
end;

initialization
  TBIFileImporters.RegisterClass(TBITeeSource);
finalization
  TBIFileImporters.UnRegisterClass(TBITeeSource);
end.
