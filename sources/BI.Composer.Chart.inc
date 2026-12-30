// The chart package supplies the optional Chart tabs for Explore.
{$IFDEF TEEPRO}
{$IF DECLARED(TDrillAnimation)}
{$DEFINE BI_DRILL_ANIMATION}
{$IFEND}
{$ENDIF}
type
  TComposerChart=class(TComposerPlot)
  private
    Plot:TBIChart;
    Pending:TTimer;
    {$IFDEF BI_DRILL_ANIMATION}
    Captured:Boolean;
    Motion:TTeeAnimationTool;
    Drill:TDrillAnimation;
    procedure Transition(GoingUp,BeforeChange,SplitBars:Boolean; Row:Integer);
    procedure FocusRow(Row:Integer);
    {$ENDIF}
    procedure Press(Sender:TObject; Button:TMouseButton; Shift:TShiftState;
                    X,Y:{$IFDEF FMX}Single{$ELSE}Integer{$ENDIF});
    procedure Enter(Sender:TObject);
  public
    constructor Create(AOwner:TComponent); override;
    procedure Display(const Source:TDataItem; const Title:string); override;
    procedure SelectRow(const Row:Integer); override;
  end;

constructor TComposerChart.Create(AOwner:TComponent);
begin
  inherited;
  {$IFDEF TEEPRO}
  SupportsGrid3D:=True;
  SupportsDonut:=True;
  {$IF CompilerVersion>=27}
  SupportsMap:=True;
  {$IFEND}
  {$ENDIF}
  Plot:=TBIChart.Create(Self);
  Control:=Plot;
  Plot.TrackRows:=True;
  Plot.Options.Others:=TBIChartOthers.No;
  Plot.Options.Direction:=TBIChartDirection.Rows;
  Plot.Options.Series2D:=TBarSeries;
  Plot.Options.Legend:=TBIChartLegend.Hide;
  Plot.Chart.OnMouseDown:=Press;
  {$IFDEF BI_DRILL_ANIMATION}
  OnDrill:=Transition;
  {$ENDIF}
  Pending:=TTimer.Create(Self);
  Pending.Enabled:=False;
  Pending.Interval:=1;
  Pending.OnTimer:=Enter;
end;

{$IFDEF BI_DRILL_ANIMATION}
procedure TComposerChart.FocusRow(Row:Integer);
var I,J:Integer;
    R:TInteger;
    Series:TChartSeries;
begin
  for J:=0 to Plot.Chart.SeriesCount-1 do
  begin
    Series:=Plot.Chart[J];
    for I:=0 to Series.Count-1 do
      if Plot.PointToRow(Series,I,R) and (R=Row) then
      begin
        Drill.Focus(Series,I);
        Exit;
      end;
  end;
end;

procedure TComposerChart.Transition(GoingUp,BeforeChange,SplitBars:Boolean; Row:Integer);
begin
  if BeforeChange then
  begin
    Captured:=False;
    if Motion<>nil then Motion.Stop;
  end
  else if not Captured then Exit;

  if not Plot.Chart.{$IFDEF FMX}IsVisible{$ELSE}Showing{$ENDIF} or
     ShowMap or Plot.Chart.View3D or (Plot.Chart.SeriesCount=0) or
     (Plot.Chart.Width<=0) or (Plot.Chart.Height<=0) then
  begin
    if Captured then Drill.Stop;
    Captured:=False;
    Exit;
  end;

  if BeforeChange then
  begin
    if Motion=nil then
    begin
      Plot.Chart.Animations.Add(TTeeAnimationTool);
      Motion:=TTeeAnimationTool(Plot.Chart.Animations[Plot.Chart.Animations.Count-1]);
      TDrillAnimation.AddTo(Motion,Plot.Chart);
      Drill:=TDrillAnimation(Motion.Animations[0]);
    end;
    Drill.SplitBars:=SplitBars;
    Drill.Capture(GoingUp);
    Captured:=True;
    if not GoingUp then FocusRow(Row);
  end
  else
  begin
    Captured:=False;
    if GoingUp then FocusRow(Row);
    Motion.Play;
  end;
end;
{$ENDIF}

procedure TComposerChart.Display(const Source:TDataItem; const Title:string);
const
  // Opaque colours with enough contrast against a light plot background.
  LineColors:array[0..11] of {$IFDEF FMX}Cardinal{$ELSE}Integer{$ENDIF}=(
    {$IFDEF FMX}
    $FF2563AD,$FFC34F11,$FF00846A,$FF8246AA,$FFB72151,$FF526474,
    $FF885132,$FF158099,$FF6C7612,$FF4338A1,$FFAC7200,$FF474747
    {$ELSE}
    $AD6325,$114FC3,$6A8400,$AA4682,$5121B7,$746452,
    $325188,$998015,$12766C,$A13843,$0072AC,$474747
    {$ENDIF});
var I:Integer;
    Multi:Boolean;
begin
  Pending.Enabled:=False;
  {$IFDEF BI_DRILL_ANIMATION}
  if Motion<>nil then Motion.Stop;
  {$ENDIF}
  Plot.Options.Items.Clear;
  Plot.Clear;
  if (Source=nil) or (Source.Count=0) then Exit;
  Multi:=Source.Items.Count=3;
  {$IFDEF TEEPRO}
  if ShowMap then
  begin
    Plot.Fill(Source.Items.AsArray);
    Exit;
  end;
  if Multi and (Style in [TComposerStyle.Surface,TComposerStyle.Tower]) then
  begin
    if Style=TComposerStyle.Surface then
      Plot.FillGridXYZ(Source.Items[0],Source.Items[1],Source.Items[2],TSurfaceSeries)
    else
      Plot.FillGridXYZ(Source.Items[0],Source.Items[1],Source.Items[2],TTowerSeries);
    Plot.Chart.View3DOptions.Zoom:=54;
    Plot.Chart.Walls.Visible:=False;
    if Plot.Chart[0] is TCustom3DGridSeries then
    begin
      TCustom3DGridSeries(Plot.Chart[0]).UseColorRange:=False;
      TCustom3DGridSeries(Plot.Chart[0]).UsePalette:=True;
      TCustom3DGridSeries(Plot.Chart[0]).PaletteStyle:=TTeePaletteStyle.psStrong;
    end;
    Plot.Chart.Legend.Visible:=False;
    Plot.Chart.Title.Visible:=False;
    Exit;
  end;
  Plot.Chart.Walls.Visible:=True;
  Plot.Chart.Axes.Depth.Visible:=False;
  Plot.Chart.View3DOptions.Zoom:=100;
  {$ENDIF}
  case Style of
    TComposerStyle.HorizontalBars: Plot.Options.Series2D:=THorizBarSeries;
    TComposerStyle.Points: Plot.Options.Series2D:=TPointSeries;
    TComposerStyle.Pie: Plot.Options.Series2D:=TPieSeries;
    {$IFDEF TEEPRO}
    TComposerStyle.Donut: Plot.Options.Series2D:=TDonutSeries;
    {$ENDIF}
    TComposerStyle.Lines: Plot.Options.Series2D:=TLineSeries;
    TComposerStyle.Areas,TComposerStyle.StackedAreas: Plot.Options.Series2D:=TAreaSeries;
  else Plot.Options.Series2D:=TBarSeries;
  end;

  Plot.Options.Stacked:=TBIChartStacked.No;
  if Multi then
  begin
    case Style of
      TComposerStyle.Bars,TComposerStyle.HorizontalBars: Plot.Options.Stacked:=TBIChartStacked.Side;
      TComposerStyle.StackedAreas,TComposerStyle.StackedBars: Plot.Options.Stacked:=TBIChartStacked.Yes;
      TComposerStyle.PercentBars: Plot.Options.Stacked:=TBIChartStacked.Stacked100;
    end;
    Plot.Options.Legend:=TBIChartLegend.Show;
    Plot.FillBySeries(Source.Items[0],Source.Items[1],Source.Items[2]);
  end
  else
  begin
    if Style in [TComposerStyle.Pie,TComposerStyle.Donut] then
      Plot.Options.Legend:=TBIChartLegend.Show
    else Plot.Options.Legend:=TBIChartLegend.Hide;
    // Keep the selected 2D style even when category labels match map codes.
    Plot.Options.Mode:=TBIChartMode.XY;
    Plot.Fill(Source.Items.AsArray);
  end;
  for I:=0 to Plot.Chart.SeriesCount-1 do
  begin
    Plot.Chart[I].Marks.Style:=TSeriesMarksStyle.smsValue;
    Plot.Chart[I].Marks.Visible:=not Multi and (Source.Count<=10);
    if Plot.Chart[I] is TPieSeries then
    begin
      Plot.Chart[I].ColorEachPoint:=True;
      Plot.Chart[I].Marks.Style:=TSeriesMarksStyle.smsPercent;
    end
    else if Multi then Plot.Chart[I].ColorEachPoint:=False;
    if Plot.Chart[I] is TLineSeries then
    begin
      Plot.Chart[I].SeriesColor:=LineColors[I mod Length(LineColors)];
      TLineSeries(Plot.Chart[I]).LinePen.Width:=2;
      TLineSeries(Plot.Chart[I]).Pointer.Visible:=Plot.Chart[I].Count<=24;
    end;
  end;
  Plot.Chart.View3D:=False;
  Plot.Chart.Zoom.Allow:=False;
  Plot.Chart.Title.Caption:=Title;
  Plot.Chart.Title.Visible:=Title<>'';
end;

procedure TComposerChart.SelectRow(const Row:Integer);
var I,J:Integer;
    R:TInteger;
    Series:TChartSeries;
begin
  Pending.Enabled:=False;
  if Plot.Chart.View3D then Exit;
  for J:=0 to Plot.Chart.SeriesCount-1 do
  begin
    Series:=Plot.Chart[J];
    Series.BeginUpdate;
    try
      for I:=0 to Series.Count-1 do
        if Plot.PointToRow(Series,I,R) then
          if Series is TPieSeries then
            TPieSeries(Series).ExplodedSlice[I]:=Ord(R=Row)*8
          else if R=Row then Series.ValueColor[I]:={$IFDEF FMX}$FF238AE0{$ELSE}$00E08A23{$ENDIF}
          else Series.ValueColor[I]:=Series.Color;
    finally
      Series.EndUpdate;
    end;
  end;
end;

procedure TComposerChart.Press(Sender:TObject; Button:TMouseButton; Shift:TShiftState;
                               X,Y:{$IFDEF FMX}Single{$ELSE}Integer{$ENDIF});
var Series:TChartSeries;
    Point:Integer;
    Row:TInteger;
begin
  if Button<>TMouseButton.mbLeft then Exit;
  Series:=Plot.Chart.SeriesList.Clicked(Round(X),Round(Y),Point);
  if (Series=nil) or not Plot.PointToRow(Series,Point,Row) then Exit;
  OnSelect(Self,Row);
  // Changing the level replaces this series. Wait until TeeChart returns.
  Pending.Enabled:=(ssDouble in Shift) and Assigned(OnEnter);
end;

procedure TComposerChart.Enter(Sender:TObject);
begin
  Pending.Enabled:=False;
  if Assigned(OnEnter) then OnEnter(Self);
end;
