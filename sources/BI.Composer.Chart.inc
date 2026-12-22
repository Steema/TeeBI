// The chart package supplies the optional Chart tabs for Explore.
type
  TComposerChart=class(TComposerPlot)
  private
    Plot:TBIChart;
    Pending:TTimer;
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
  Pending:=TTimer.Create(Self);
  Pending.Enabled:=False;
  Pending.Interval:=1;
  Pending.OnTimer:=Enter;
end;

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
    TComposerStyle.Lines: Plot.Options.Series2D:=TLineSeries;
    TComposerStyle.Areas,TComposerStyle.StackedAreas: Plot.Options.Series2D:=TAreaSeries;
  else Plot.Options.Series2D:=TBarSeries;
  end;

  Plot.Options.Stacked:=TBIChartStacked.No;
  if Multi then
  begin
    case Style of
      TComposerStyle.Bars: Plot.Options.Stacked:=TBIChartStacked.Side;
      TComposerStyle.StackedAreas,TComposerStyle.StackedBars: Plot.Options.Stacked:=TBIChartStacked.Yes;
      TComposerStyle.PercentBars: Plot.Options.Stacked:=TBIChartStacked.Stacked100;
    end;
    Plot.Options.Legend:=TBIChartLegend.Show;
    Plot.FillBySeries(Source.Items[0],Source.Items[1],Source.Items[2]);
  end
  else
  begin
    Plot.Options.Legend:=TBIChartLegend.Hide;
    Plot.Fill(Source.Items.AsArray);
  end;
  for I:=0 to Plot.Chart.SeriesCount-1 do
  begin
    Plot.Chart[I].Marks.Style:=TSeriesMarksStyle.smsValue;
    Plot.Chart[I].Marks.Visible:=not Multi and (Source.Count<=10);
    if Multi then
       Plot.Chart[I].ColorEachPoint:=False;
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
          if R=Row then Series.ValueColor[I]:=$00E08A23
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
