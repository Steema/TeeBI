{$IFDEF TEEPRO}
function TBIChart.TryGeometry(const Data:TDataArray):Boolean;
{$IF CompilerVersion>=27}
var Table,G,LabelField,Field:TDataItem;
    Series:TMapSeries;
    Rows:TList<TInteger>;
    I,J,Row,N:TInteger;
    Name:string;
{$IFEND}
begin
  result:=False;
  {$IF CompilerVersion>=27}
  if not (Options.Mode in [TBIChartMode.Automatic,TBIChartMode.Geographic]) then Exit;
  Table:=Data[0];
  if not Table.AsTable then Table:=Table.Parent;
  if (Table=nil) or ((Data[0]=Table) and (Data.Count<>1)) then Exit;
  if (Data[0]<>Table) and (Data.Count<>Table.Items.Count) then Exit;
  for Field in Data do
    if (Field<>Table) and (Field.Parent<>Table) then Exit;

  G:=TBIAnalyzer.Geometry(Table);
  if (G=nil) or ((Data[0]<>Table) and (Data.IndexOf(G)<0)) then Exit;
  LabelField:=nil;
  for Name in ['Name','NOM','nombre','NOMCOMAR','areaname','CITY_NAME','STATE_NAME','FeatureID'] do
  begin
    LabelField:=Table.Items.Find(Name);
    if LabelField<>nil then Break;
  end;

  if LabelField<>nil then LabelField.Load;
  // A geometry layer cannot reuse a built-in world series.
  RealMode:=TBIChartMode.XY;
  Clear;
  Series:=TMapSeries.Create(Chart);
  Chart.AddSeries(Series);
  Series.Pointer.SizeUnits:=TPointerSizeUnits.suPixels;
  Series.Pointer.SizeFloat:=3;
  Series.Pointer.Brush.Color:={$IFDEF FMX}$FF2563AD{$ELSE}$AD6325{$ENDIF};
  Rows:=StartRows(Series);
  if Index=nil then N:=G.Count else N:=Length(Index);
  Series.BeginUpdate;
  try
    for I:=0 to N-1 do
    begin
      if Index=nil then Row:=I else Row:=Index[I];
      if G.Missing[Row] then Continue;
      J:=Series.Count;
      TTeeGeoJSONSource.LoadFromText(Series,G.TextData[Row]);
      while J<Series.Count do
      begin
        if Series.Shapes[J].Points.Count=1 then
          Series.ValueColor[J]:=Series.Pointer.Brush.Color;
        if Rows<>nil then Rows.Add(Row);
        if (LabelField<>nil) and not LabelField.Missing[Row] then
          Series.Labels[J]:=LabelField.DataToString(Row);
        Inc(J);
      end;
    end;
  finally
    Series.EndUpdate;
  end;
  result:=Series.Count>0;
  if not result then
  begin
    Series.Free;
    Exit;
  end;
  TGeoChart.AddPointBackground(Chart);
  RealMode:=TBIChartMode.Geographic;
  Chart.View3D:=False;
  Chart.ShowHideAxesWalls(False);
  Chart.Legend.Visible:=Options.Legend=TBIChartLegend.Show;
  {$IFEND}
end;
{$ENDIF}

procedure ApplyPointColor(const Series:TChartSeries; const Colors:TDataItem;
                          const Row:TInteger; const Point:Integer);
var Value:Double;
begin
  if (Colors=nil) or (Point<0) or Colors.Missing[Row] then Exit;
  Value:=Colors.NumberAt(Row);
  if (Value>=0) and (Value<=$FFFFFF) then
     Series.ValueColor[Point]:=Round(Value){$IFDEF FMX} or $FF000000{$ENDIF};
end;

{$IFDEF TEEPRO}
type TCustomStackSeriesAccess=class(TCustomStackSeries);
{$ENDIF}

procedure TBIChart.ApplyAutoAxes;
const MinRatio=10;
var Scales,Sorted:TArray<Double>;
    I,J,N,First:Integer;
    S:TChartSeries;
    Vertical:Boolean;
    Value,Gap,Best,Cut:Double;
    Primary,Secondary:TChartAxis;

  procedure LabelAxis(const Axis:TChartAxis);
  var Item:TChartSeries;
      Names:string;
  begin
    if Axis.Title.Caption<>'' then Exit;
    Names:='';
    for Item in Chart.SeriesList do
      if Item.Active and (Item.Title<>'') and
         ((Vertical and (Item.GetVertAxis=Axis)) or
          (not Vertical and (Item.GetHorizAxis=Axis))) then
      begin
        if Names<>'' then Names:=Names+', ';
        Names:=Names+Item.Title;
        if Length(Names)>60 then Exit;
      end;
    Axis.Title.Caption:=Names;
  end;

begin
  if (Chart.SeriesCount<2) or not Chart.AxisVisible then Exit;
  SetLength(Scales,Chart.SeriesCount);
  First:=-1;
  N:=0;
  Vertical:=True;
  for I:=0 to Chart.SeriesCount-1 do
  begin
    S:=Chart[I];
    if not S.Active or not S.UseAxis or (S.Count=0) then Continue;
    if S.HasZValues or S.MandatoryValueList.DateTime or
       (S.VertAxis<>TVertAxis.aLeftAxis) or (S.HorizAxis<>THorizAxis.aBottomAxis) then Exit;
    if (S is TCustomBarSeries) and
       (TCustomBarSeries(S).MultiBar in [TMultiBar.mbStacked,TMultiBar.mbStacked100,TMultiBar.mbSelfStack]) then Exit;
    {$IFDEF TEEPRO}
    if (S is TCustomStackSeries) and
       (TCustomStackSeriesAccess(S).Stacked in [cssStack,cssStack100]) then Exit;
    {$ENDIF}
    if First<0 then Vertical:=S.YMandatory
    else if S.YMandatory<>Vertical then Exit;

    // Absolute peaks work for negative data and for constant series too.
    for J:=0 to S.Count-1 do
      if not S.IsNull(J) then
      begin
        Value:=Abs(S.MandatoryValueList.Value[J]);
        if not IsNan(Value) and not IsInfinite(Value) and (Value>Scales[I]) then
          Scales[I]:=Value;
      end;
    if Scales[I]>0 then
    begin
      if First<0 then First:=I;
      Inc(N);
    end;
  end;
  if N<2 then Exit;
  if Vertical then
  begin
    Primary:=Chart.Axes.Left;
    Secondary:=Chart.Axes.Right;
  end
  else
  begin
    Primary:=Chart.Axes.Bottom;
    Secondary:=Chart.Axes.Top;
  end;
  if not Primary.Visible or not Secondary.Visible or not Primary.Automatic or
     not Secondary.Automatic or Primary.Logarithmic or Secondary.Logarithmic then Exit;

  // Split at the largest multiplicative gap, keeping the first scale primary.
  Sorted:=Copy(Scales);
  TArray.Sort<Double>(Sorted);
  Best:=0;
  Cut:=0;
  for I:=Length(Sorted)-N+1 to High(Sorted) do
    if Sorted[I-1]<=Sorted[I]/MinRatio then
    begin
      Gap:=Ln(Sorted[I])-Ln(Sorted[I-1]);
      if Gap>Best then
      begin
        Best:=Gap;
        Cut:=Sorted[I];
      end;
    end;
  if Cut=0 then Exit;
  for I:=0 to High(Scales) do
    if (Scales[I]>0) and ((Scales[I]>=Cut)<>(Scales[First]>=Cut)) then
      if Vertical then Chart[I].VertAxis:=TVertAxis.aRightAxis
      else Chart[I].HorizAxis:=THorizAxis.aTopAxis;
  LabelAxis(Primary);
  LabelAxis(Secondary);
end;

procedure TBIChartOptions.ApplyAutoLegend;
const MaxItems=100;
var Series:TChartSeries;
begin
  if (FLegend<>TBIChartLegend.Automatic) or not IChart.Chart.Legend.Visible then Exit;

  for Series in IChart.Chart.SeriesList do
      if Series.Active and Series.CanShowInLegend and (Series.Count>MaxItems) and
         (Series.CountLegendItems>MaxItems) then
      begin
        // Palette series can describe many points with just a few entries.
        IChart.Chart.Legend.Hide;
        Exit;
      end;
end;

// Only style ordinary bars and points. Other series own their color semantics.
procedure TBIChartOptions.ApplyAutoColors(const Axis:TDataItem);

  function Temporal(const Field:TDataItem):Boolean;
  begin
    result:=(Field<>nil) and ((Field.Kind=dkDateTime) or IsDatePart(Field));
  end;

var Series:TChartSeries;
    Bars:Boolean;
begin
  if (IChart.Chart.SeriesCount<>1) or (FItems.Group<>nil) or (FItems.Colors<>nil) then
     Exit;

  Series:=IChart.Chart[0];
  Bars:=(Series.ClassType=TBarSeries) or (Series.ClassType=THorizBarSeries);

  if not Bars then
  begin
    if Series.ClassType<>TPointSeries then Exit;
    // Enabling ColorEachPoint resets Pointer.Color in TeeChart.
    if TPointSeries(Series).Pointer.Color<>clTeeColor then Exit;
    if not HasLabels(Series) then Exit;
  end;

  if not (Temporal(Axis) or Temporal(FItems.X) or Temporal(FItems.Text) or
          Series.NotMandatoryValueList.DateTime) then
     Series.ColorEachPoint:=True;
end;

// Input is a flat summary with one row per (axis, series) intersection.
// Preserve the original summary row even when TeeChart needs null placeholders.
procedure TBIChart.FillBySeries(const Axis,Split,Measure:TDataItem);
var Rows:array of array of TInteger;
    X,S:TNativeInteger;
    I,R:TInteger;
    Values:TList<TInteger>;
    Series:TChartSeries;
    LabelText:string;
begin
  Options.Items.Clear;
  Clear;
  if Axis.Count=0 then Exit;
  Axis.Stats;
  Split.Stats;
  if (Axis.DataMap=nil) or (Split.DataMap=nil) then Exit;

  SetLength(Rows,Split.DataMap.Count,Axis.DataMap.Count);
  for I:=0 to Axis.Count-1 do
    if not Axis.Missing[I] and not Split.Missing[I] and
       Axis.FindInMap(I,X) and Split.FindInMap(I,S) then
    begin
      if Rows[S,X]<>0 then raise EArgumentException.Create('Duplicate series intersection');
      Rows[S,X]:=I+1;
    end;

  for S:=0 to High(Rows) do
  begin
    Series:=Chart.NewSeries(Options.Series2D);
    Chart.SetAxesTitles(Series,Axis.Name,Measure.Name);
    Series.Title:=Split.DataMap.AsString(S);
    Values:=StartRows(Series);
    Series.BeginUpdate;
    try
      for X:=0 to High(Rows[S]) do
      begin
        R:=Rows[S,X]-1;
        if R<0 then LabelText:=Axis.DataMap.AsString(X)
        else LabelText:=Axis.DataToString(R);
        if (R<0) or Measure.Missing[R] then
        begin
          Series.AddNull(LabelText);
          R:=-1;
        end
        else Series.Add(Measure.NumberAt(R),LabelText);
        if Values<>nil then Values.Add(R);
      end;
    finally
      Series.EndUpdate;
    end;
  end;
  Options.Finish;
end;

{$IFDEF TEEPRO}
procedure TBIChart.FillGridXYZ(const X,Y,Z:TDataItem; const SeriesClass:TChartSeriesClass);
var Rows:TList<TInteger>;
    I:TInteger;
    Previous:TChartSeriesClass;
begin
  if (Z.Count<>X.Count) or not TBIAnalyzer.FormsGrid(X,Y) then
    raise EArgumentException.Create('Expected a complete coordinate grid');
  Options.Items.Clear;
  Clear;
  Previous:=Chart.Series3D;
  try
    Chart.Series3D:=SeriesClass;
    TThreeDChart.CreateXYZ(Chart,X,Y,Z,nil,True);
  finally
    Chart.Series3D:=Previous;
  end;
  Rows:=StartRows(Chart[0]);
  if Rows<>nil then
    for I:=0 to X.Count-1 do Rows.Add(I);
end;
{$ENDIF}
